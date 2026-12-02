import 'package:flutter/material.dart';
import 'package:magique_core/core/constants/app_version.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/offline_sync_queue.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/step_up_pin_dialog.dart';
import 'package:magique_ui/shared/widgets/top_header_bar.dart';
import 'settings_hardware_tab.dart';
import 'package:magique_core/core/models/settings_models.dart';

enum _SettingsSection {
  preferences,
  organization,
  hardware,
  policies,
  finance,
  notifications,
  system,
}

class _NavItem {
  final _SettingsSection section;
  final String label;
  final IconData icon;
  const _NavItem(this.section, this.label, this.icon);
}

class SettingsScreen extends StatefulWidget {
  final AppState state;

  const SettingsScreen({super.key, required this.state});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  _SettingsSection _activeSection = _SettingsSection.preferences;
  bool _isLoading = false;
  bool _isSavingOrg = false;
  bool _isSavingNotifications = false;
  bool _isSendingTestAlert = false;
  bool _isSyncingOffline = false;

  late SettingsCapabilities _capabilities;
  OrganizationProfileData _org = const OrganizationProfileData();
  PolicySettingsData _policies = const PolicySettingsData();
  FinanceSettingsData _finance = const FinanceSettingsData();
  NotificationSettingsData _notifications = const NotificationSettingsData();
  List<HardwareDeviceRecord> _hardwareDevices = const [];

  // Company-level Locations & Departments explorer
  String? _selectedOrgCompanyId;
  List<LocationRecord> _locations = const [];
  List<DepartmentRecord> _departments = const [];
  bool _loadingOrgChildren = false;

  // Organization form controllers
  final _holdingNameCtrl = TextEditingController();
  final _hqAddressCtrl = TextEditingController();
  final _tinCtrl = TextEditingController();
  final _vrnCtrl = TextEditingController();
  final _contactEmailCtrl = TextEditingController();
  final _contactPhoneCtrl = TextEditingController();
  String _orgCurrency = 'TZS';

  // Finance form controllers
  final _vatCtrl = TextEditingController();
  final _paymentTermsCtrl = TextEditingController();
  final _invoiceFooterCtrl = TextEditingController();
  String _financeCurrency = 'TZS';
  bool _traEfdEnabled = false;

  // Bank & Disbursement form controllers
  final _bankNameCtrl = TextEditingController();
  final _bankAccountNameCtrl = TextEditingController();
  final _bankAccountNumberCtrl = TextEditingController();
  final _bankSwiftCtrl = TextEditingController();
  final _bankBranchCtrl = TextEditingController();
  final _lipaNambaCtrl = TextEditingController();

  // Document Template & Policy form controllers
  String _invoiceTemplateStyle = 'corporate';
  final _quotationDaysCtrl = TextEditingController(text: '14');
  final _deliveryDisclaimerCtrl = TextEditingController();

  // Notification form controllers
  final _smtpHostCtrl = TextEditingController();
  final _smtpFromCtrl = TextEditingController();
  final _webhookUrlCtrl = TextEditingController();
  bool _sseEnabled = true;
  bool _emailEnabled = false;
  bool _webhookEnabled = false;

  @override
  void initState() {
    super.initState();
    _capabilities = SettingsCapabilities.fromRoleFallback(widget.state.currentRole);
    _syncControllersFromModels();
    if (widget.state.businessUnits.isNotEmpty) {
      _selectedOrgCompanyId = widget.state.currentPersona.businessUnitId ?? widget.state.businessUnits.first.id;
    }
    _hydrateFromBackend();
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.currentRole != widget.state.currentRole) {
      _capabilities = SettingsCapabilities.fromRoleFallback(widget.state.currentRole);
      _ensureValidActiveSection();
      _hydrateFromBackend();
    }
  }

  @override
  void dispose() {
    _holdingNameCtrl.dispose();
    _hqAddressCtrl.dispose();
    _tinCtrl.dispose();
    _vrnCtrl.dispose();
    _contactEmailCtrl.dispose();
    _contactPhoneCtrl.dispose();
    _vatCtrl.dispose();
    _paymentTermsCtrl.dispose();
    _invoiceFooterCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccountNameCtrl.dispose();
    _bankAccountNumberCtrl.dispose();
    _bankSwiftCtrl.dispose();
    _bankBranchCtrl.dispose();
    _lipaNambaCtrl.dispose();
    _quotationDaysCtrl.dispose();
    _deliveryDisclaimerCtrl.dispose();
    _smtpHostCtrl.dispose();
    _smtpFromCtrl.dispose();
    _webhookUrlCtrl.dispose();
    super.dispose();
  }

  void _syncControllersFromModels() {
    _holdingNameCtrl.text = _org.holdingName;
    _hqAddressCtrl.text = _org.hqAddress;
    _tinCtrl.text = _org.tinNumber;
    _vrnCtrl.text = _org.vrnNumber;
    _contactEmailCtrl.text = _org.contactEmail;
    _contactPhoneCtrl.text = _org.contactPhone;
    _orgCurrency = _org.defaultCurrency;

    _vatCtrl.text = _finance.defaultVatPercent.toStringAsFixed(
      _finance.defaultVatPercent == _finance.defaultVatPercent.roundToDouble() ? 0 : 1,
    );
    _paymentTermsCtrl.text = _finance.defaultPaymentTermsDays.toString();
    _invoiceFooterCtrl.text = _finance.invoiceFooterNote;
    _financeCurrency = _finance.baseCurrency;
    _traEfdEnabled = _finance.traEfdEnabled;
    _bankNameCtrl.text = _finance.bankName;
    _bankAccountNameCtrl.text = _finance.bankAccountName;
    _bankAccountNumberCtrl.text = _finance.bankAccountNumber;
    _bankSwiftCtrl.text = _finance.bankSwift;
    _bankBranchCtrl.text = _finance.bankBranch;
    _lipaNambaCtrl.text = _finance.lipaNamba;
    _invoiceTemplateStyle = _finance.invoiceTemplateStyle;
    _quotationDaysCtrl.text = _finance.quotationValidityDays.toString();
    _deliveryDisclaimerCtrl.text = _finance.deliveryNoteDisclaimer;

    _sseEnabled = _notifications.sseEnabled;
    _emailEnabled = _notifications.emailEnabled;
    _webhookEnabled = _notifications.webhookEnabled;
    _smtpHostCtrl.text = _notifications.smtpHost;
    _smtpFromCtrl.text = _notifications.smtpFrom;
  }

  List<_NavItem> _visibleNavItems() {
    final sw = widget.state.isSwahili;
    return [
      _NavItem(_SettingsSection.preferences, sw ? 'Mapendeleo Yangu' : 'My Preferences', Icons.person_outline_rounded),
      _NavItem(_SettingsSection.organization, sw ? 'Shirika na Makampuni' : 'Organization', Icons.business_outlined),
      if (_capabilities.canAccessHardwareSection)
        _NavItem(_SettingsSection.hardware, sw ? 'Vifaa na Printa' : 'Hardware & Devices', Icons.print_outlined),
      if (_capabilities.canManageSecurityPolicies)
        _NavItem(_SettingsSection.policies, sw ? 'Usalama na Sera' : 'Policies & Security', Icons.shield_outlined),
      if (_capabilities.canManageFinance)
        _NavItem(_SettingsSection.finance, sw ? 'Fedha na Kodi' : 'Finance & Tax', Icons.receipt_long_outlined),
      if (_capabilities.canManageNotifications)
        _NavItem(_SettingsSection.notifications, sw ? 'Arifa' : 'Notifications', Icons.notifications_none_rounded),
      _NavItem(_SettingsSection.system, sw ? 'Usawazishaji (Sync)' : 'Offline & Sync', Icons.cloud_sync_outlined),
    ];
  }

  void _ensureValidActiveSection() {
    final allowed = _visibleNavItems().map((n) => n.section).toSet();
    if (!allowed.contains(_activeSection)) {
      _activeSection = _SettingsSection.preferences;
    }
  }

  Future<void> _hydrateFromBackend() async {
    if (!ApiService.hasActiveSession) return;
    if (mounted) setState(() => _isLoading = true);

    final results = await Future.wait<dynamic>([
      ApiService.fetchEnterpriseSettings(),
      ApiService.fetchHardwareDevices(),
    ]);

    if (!mounted) return;
    final settingsJson = results[0] as Map<String, dynamic>?;
    final hwList = results[1] as List<Map<String, dynamic>>?;

    setState(() {
      if (settingsJson != null) {
        if (settingsJson['capabilities'] is Map) {
          _capabilities = SettingsCapabilities.fromJson(Map<String, dynamic>.from(settingsJson['capabilities'] as Map));
        }
        if (settingsJson['organization'] is Map) {
          _org = OrganizationProfileData.fromJson(Map<String, dynamic>.from(settingsJson['organization'] as Map));
        }
        if (settingsJson['policies'] is Map) {
          _policies = PolicySettingsData.fromJson(Map<String, dynamic>.from(settingsJson['policies'] as Map));
        }
        if (settingsJson['finance'] is Map) {
          _finance = FinanceSettingsData.fromJson(Map<String, dynamic>.from(settingsJson['finance'] as Map));
        }
        if (settingsJson['notifications'] is Map) {
          _notifications = NotificationSettingsData.fromJson(Map<String, dynamic>.from(settingsJson['notifications'] as Map));
        }
        _syncControllersFromModels();
      }
      if (hwList != null) {
        _hardwareDevices = hwList.map(HardwareDeviceRecord.fromJson).toList();
      }
      _isLoading = false;
      _ensureValidActiveSection();
    });

    if (_selectedOrgCompanyId != null) {
      await _loadCompanyChildren(_selectedOrgCompanyId!);
    }
  }

  Future<void> _refreshHardwareOnly() async {
    if (!ApiService.hasActiveSession) return;
    final hwList = await ApiService.fetchHardwareDevices();
    if (!mounted || hwList == null) return;
    setState(() {
      _hardwareDevices = hwList.map(HardwareDeviceRecord.fromJson).toList();
    });
  }

  Future<void> _loadCompanyChildren(String buId) async {
    if (!ApiService.hasActiveSession) return;
    setState(() => _loadingOrgChildren = true);
    final res = await Future.wait<dynamic>([
      ApiService.fetchLocationsByCompany(buId),
      ApiService.fetchDepartmentsByCompany(buId),
    ]);
    if (!mounted) return;
    setState(() {
      _locations = ((res[0] as List<Map<String, dynamic>>?) ?? const []).map(LocationRecord.fromJson).toList();
      _departments = ((res[1] as List<Map<String, dynamic>>?) ?? const []).map(DepartmentRecord.fromJson).toList();
      _loadingOrgChildren = false;
    });
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.dangerRed : AppColors.successGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ─── ACTIONS ────────────────────────────────────────────────────────────────

  Future<void> _saveOrganizationProfile() async {
    setState(() => _isSavingOrg = true);
    final res = await ApiService.updateOrganizationSettings(
      holdingName: _holdingNameCtrl.text.trim(),
      hqAddress: _hqAddressCtrl.text.trim(),
      tinNumber: _tinCtrl.text.trim(),
      vrnNumber: _vrnCtrl.text.trim(),
      contactEmail: _contactEmailCtrl.text.trim(),
      contactPhone: _contactPhoneCtrl.text.trim(),
      defaultCurrency: _orgCurrency,
    );
    if (!mounted) return;
    setState(() => _isSavingOrg = false);
    if (res['success'] == true) {
      _showSnack('Organization profile saved.');
    } else {
      _showSnack(res['error']?.toString() ?? 'Could not save organization profile.', isError: true);
    }
  }

  Future<void> _savePoliciesWithStepUp() async {
    final result = await MagiqueStepUpPinDialog.show<PolicySettingsData>(
      context: context,
      title: 'Confirm Security Policy Update',
      subtitle: 'Enter your 4-digit PIN to apply system-wide security & operational rules.',
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        'Dual-PIN Asset Checkout': _policies.requireDualPinCheckout ? 'Required' : 'Optional',
        'Login Lockout': '${_policies.maxLoginAttempts} attempts',
        'PIN Lockout': '${_policies.maxPinAttempts} attempts',
        'Credit Limit Hold': _policies.enforceCreditLimitHold ? 'Enforced' : 'Bypassed',
      },
      onAuthorize: (pin) async {
        final res = await ApiService.updatePolicySettings(
          adminPin: pin,
          requireDualPinCheckout: _policies.requireDualPinCheckout,
          forceFirstLoginPinRotation: _policies.forceFirstLoginPinRotation,
          maxLoginAttempts: _policies.maxLoginAttempts,
          maxPinAttempts: _policies.maxPinAttempts,
          barAutoRestockAlerts: _policies.barAutoRestockAlerts,
          barMandatoryBlindAudit: _policies.barMandatoryBlindAudit,
          enforceCreditLimitHold: _policies.enforceCreditLimitHold,
        );
        if (res['success'] == true) {
          final parsed = PolicySettingsData.fromJson(Map<String, dynamic>.from(res['data'] as Map));
          return StepUpAuthOutcome(success: true, data: parsed);
        }
        return StepUpAuthOutcome(success: false, error: res['error']?.toString() ?? 'Invalid PIN.');
      },
    );

    if (result != null && mounted) {
      setState(() => _policies = result);
      _showSnack('Security & operational policies updated.');
    }
  }

  Future<void> _saveFinanceWithStepUp() async {
    final vat = double.tryParse(_vatCtrl.text.trim()) ?? _finance.defaultVatPercent;
    final terms = int.tryParse(_paymentTermsCtrl.text.trim()) ?? _finance.defaultPaymentTermsDays;

    final result = await MagiqueStepUpPinDialog.show<FinanceSettingsData>(
      context: context,
      title: 'Confirm Finance & Tax Update',
      subtitle: 'Enter your 4-digit PIN to save tax rates and billing defaults.',
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        'Default VAT': '${vat.toStringAsFixed(1)}%',
        'Payment Terms': '$terms days',
        'Base Currency': _financeCurrency,
        'TRA EFD': _traEfdEnabled ? 'Enabled' : 'Disabled',
      },
      onAuthorize: (pin) async {
        final res = await ApiService.updateFinanceSettings(
          adminPin: pin,
          defaultVatPercent: vat,
          defaultPaymentTermsDays: terms,
          baseCurrency: _financeCurrency,
          traEfdEnabled: _traEfdEnabled,
          invoiceFooterNote: _invoiceFooterCtrl.text.trim(),
        );
        if (res['success'] == true) {
          final parsed = FinanceSettingsData.fromJson(Map<String, dynamic>.from(res['data'] as Map));
          final merged = FinanceSettingsData(
            defaultVatPercent: parsed.defaultVatPercent,
            defaultPaymentTermsDays: parsed.defaultPaymentTermsDays,
            baseCurrency: parsed.baseCurrency,
            traEfdEnabled: parsed.traEfdEnabled,
            invoiceFooterNote: _invoiceFooterCtrl.text.trim(),
            bankName: _bankNameCtrl.text.trim().isNotEmpty ? _bankNameCtrl.text.trim() : _finance.bankName,
            bankAccountName: _bankAccountNameCtrl.text.trim().isNotEmpty ? _bankAccountNameCtrl.text.trim() : _finance.bankAccountName,
            bankAccountNumber: _bankAccountNumberCtrl.text.trim().isNotEmpty ? _bankAccountNumberCtrl.text.trim() : _finance.bankAccountNumber,
            bankSwift: _bankSwiftCtrl.text.trim().isNotEmpty ? _bankSwiftCtrl.text.trim() : _finance.bankSwift,
            bankBranch: _bankBranchCtrl.text.trim().isNotEmpty ? _bankBranchCtrl.text.trim() : _finance.bankBranch,
            lipaNamba: _lipaNambaCtrl.text.trim().isNotEmpty ? _lipaNambaCtrl.text.trim() : _finance.lipaNamba,
            invoiceTemplateStyle: _invoiceTemplateStyle,
            quotationValidityDays: int.tryParse(_quotationDaysCtrl.text.trim()) ?? _finance.quotationValidityDays,
            deliveryNoteDisclaimer: _deliveryDisclaimerCtrl.text.trim().isNotEmpty ? _deliveryDisclaimerCtrl.text.trim() : _finance.deliveryNoteDisclaimer,
            codeSequences: parsed.codeSequences,
          );
          return StepUpAuthOutcome(success: true, data: merged);
        }
        return StepUpAuthOutcome(success: false, error: res['error']?.toString() ?? 'Invalid PIN.');
      },
    );

    if (result != null && mounted) {
      setState(() {
        _finance = result;
        _syncControllersFromModels();
      });
      _showSnack('Finance & tax defaults saved.');
    }
  }

  Future<void> _saveNotificationChannels() async {
    setState(() => _isSavingNotifications = true);
    final res = await ApiService.updateNotificationSettings(
      sseEnabled: _sseEnabled,
      emailEnabled: _emailEnabled,
      webhookEnabled: _webhookEnabled,
      webhookUrl: _webhookUrlCtrl.text.trim().isEmpty ? null : _webhookUrlCtrl.text.trim(),
      smtpHost: _smtpHostCtrl.text.trim(),
      smtpFrom: _smtpFromCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSavingNotifications = false);
    if (res['success'] == true) {
      setState(() {
        _notifications = NotificationSettingsData.fromJson(Map<String, dynamic>.from(res['data'] as Map));
        _webhookUrlCtrl.clear();
      });
      _showSnack('Notification channels saved.');
    } else {
      _showSnack(res['error']?.toString() ?? 'Could not save notification settings.', isError: true);
    }
  }

  Future<void> _sendTestAlert() async {
    setState(() => _isSendingTestAlert = true);
    final res = await ApiService.sendTestNotification();
    if (!mounted) return;
    setState(() => _isSendingTestAlert = false);
    if (res['success'] == true) {
      _showSnack('Test alert sent — check the bell icon in the header.');
      widget.state.syncNotificationsFromApi();
    } else {
      _showSnack(res['error']?.toString() ?? 'Failed to send test alert.', isError: true);
    }
  }

  Future<void> _syncOfflineQueueNow() async {
    setState(() => _isSyncingOffline = true);
    final synced = await OfflineSyncQueue().processSyncQueue();
    if (!mounted) return;
    setState(() => _isSyncingOffline = false);
    _showSnack(synced > 0 ? 'Synced $synced queued operation(s).' : 'No pending offline operations.');
  }

  // ─── CLEAN MODALS ───────────────────────────────────────────────────────────

  void _showChangeOwnPinDialog() {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Change Security PIN', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                TextField(
                  controller: oldCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Current PIN', counterText: ''),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'New 4-Digit PIN', counterText: ''),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Confirm New PIN', counterText: ''),
                ),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(err!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5)),
                ],
              ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final n = newCtrl.text.trim();
                      if (n.length != 4 || int.tryParse(n) == null) {
                        setDlg(() => err = 'Enter a valid 4-digit numeric PIN.');
                        return;
                      }
                      if (n != confirmCtrl.text.trim()) {
                        setDlg(() => err = 'New PIN and confirmation do not match.');
                        return;
                      }
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      final res = await ApiService.changePin(
                        oldPin: oldCtrl.text.trim().isEmpty ? null : oldCtrl.text.trim(),
                        newPin: n,
                      );
                      if (!ctx.mounted) return;
                      if (res['success'] == true) {
                        Navigator.of(ctx).pop();
                        _showSnack('Security PIN updated.');
                      } else {
                        setDlg(() {
                          saving = false;
                          err = res['error']?.toString() ?? 'Could not update PIN.';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Update PIN'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditBusinessUnitModal(BusinessUnit bu) {
    final nameCtrl = TextEditingController(text: bu.name);
    final typeCtrl = TextEditingController(text: bu.businessType);
    final locCtrl = TextEditingController(text: bu.officeLocation);
    final tinCtrl = TextEditingController(text: bu.tinNumber ?? '');
    final vrnCtrl = TextEditingController(text: bu.vrnNumber ?? '');
    String currency = bu.currency;
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Edit ${bu.code}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Company Name')),
                  const SizedBox(height: 12),
                  TextField(controller: typeCtrl, decoration: const InputDecoration(labelText: 'Business Sector')),
                  const SizedBox(height: 12),
                  TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Office Address')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: tinCtrl, decoration: const InputDecoration(labelText: 'TIN Number'))),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: vrnCtrl, decoration: const InputDecoration(labelText: 'VRN Number'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: ['TZS', 'USD', 'KES', 'EUR'].contains(currency) ? currency : 'TZS',
                    decoration: const InputDecoration(labelText: 'Currency'),
                    items: const [
                      DropdownMenuItem(value: 'TZS', child: Text('TZS')),
                      DropdownMenuItem(value: 'USD', child: Text('USD')),
                      DropdownMenuItem(value: 'KES', child: Text('KES')),
                      DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                    ],
                    onChanged: (v) => setDlg(() => currency = v ?? 'TZS'),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(err!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      final res = await ApiService.updateBusinessUnit(
                        id: bu.id,
                        name: nameCtrl.text.trim(),
                        businessType: typeCtrl.text.trim(),
                        officeLocation: locCtrl.text.trim(),
                        taxIdentificationNumber: tinCtrl.text.trim(),
                        vrnNumber: vrnCtrl.text.trim(),
                        currency: currency,
                      );
                      if (!ctx.mounted) return;
                      if (res['success'] == true) {
                        Navigator.of(ctx).pop();
                        await widget.state.syncAllLiveDataFromApi();
                        _showSnack('${bu.code} updated.');
                      } else {
                        setDlg(() {
                          saving = false;
                          err = res['error']?.toString() ?? 'Update failed.';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddLocationDialog(String buId) {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    String locType = 'Warehouse';
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Add Physical Location', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 400),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                Row(
                  children: [
                    Expanded(child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Code', hintText: 'WH-02'))),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        initialValue: locType,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'HeadOffice', child: Text('Head Office')),
                          DropdownMenuItem(value: 'Branch', child: Text('Branch')),
                          DropdownMenuItem(value: 'Warehouse', child: Text('Warehouse')),
                          DropdownMenuItem(value: 'Studio', child: Text('Studio')),
                          DropdownMenuItem(value: 'Bar', child: Text('Bar / Lounge')),
                          DropdownMenuItem(value: 'Venue', child: Text('Venue')),
                        ],
                        onChanged: (v) => setDlg(() => locType = v ?? 'Warehouse'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Location Name')),
                const SizedBox(height: 12),
                TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address')),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(err!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5)),
                ],
              ],
            ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      final res = await ApiService.createLocation(
                        businessUnitId: buId,
                        code: codeCtrl.text.trim(),
                        name: nameCtrl.text.trim(),
                        locationType: locType,
                        address: addrCtrl.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      if (res['success'] == true) {
                        Navigator.of(ctx).pop();
                        _loadCompanyChildren(buId);
                        _showSnack('Location added.');
                      } else {
                        setDlg(() {
                          saving = false;
                          err = res['error']?.toString() ?? 'Could not add location.';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Add Location'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddDepartmentDialog(String buId) {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Add Department', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 380),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Code', hintText: 'OPS')),
                const SizedBox(height: 12),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Department Name')),
                const SizedBox(height: 12),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description (optional)')),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(err!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5)),
                ],
              ],
            ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      final res = await ApiService.createDepartment(
                        businessUnitId: buId,
                        code: codeCtrl.text.trim(),
                        name: nameCtrl.text.trim(),
                        description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      if (res['success'] == true) {
                        Navigator.of(ctx).pop();
                        _loadCompanyChildren(buId);
                        _showSnack('Department added.');
                      } else {
                        setDlg(() {
                          saving = false;
                          err = res['error']?.toString() ?? 'Could not add department.';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Add Department'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── BUILD ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final navItems = _visibleNavItems();
    final isWide = MediaQuery.of(context).size.width >= 860;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 28 : 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clean minimal page header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.state.isSwahili ? 'Mipangilio' : 'Settings',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.state.isSwahili
                          ? 'Simamia akaunti yako, shirika, vifaa na sera za mfumo.'
                          : 'Manage your preferences, organization, hardware, and workspace policies.',
                      style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              if (_isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 20),

          if (!isWide) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: navItems.map((item) {
                  final selected = item.section == _activeSection;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: selected,
                      avatar: Icon(item.icon, size: 16, color: selected ? AppColors.primaryBlue : AppColors.textSecondary),
                      label: Text(item.label),
                      onSelected: (_) => setState(() => _activeSection = item.section),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],

          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isWide) ...[
                  SizedBox(
                    width: 220,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: navItems.map((item) {
                        final selected = item.section == _activeSection;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => _activeSection = item.section),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: selected ? AppColors.primaryBlueTint : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    item.icon,
                                    size: 18,
                                    color: selected ? AppColors.primaryBlue : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                        color: selected ? AppColors.primaryBlue : AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(width: 28),
                ],
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 36),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: _buildActiveSection(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSection() {
    switch (_activeSection) {
      case _SettingsSection.preferences:
        return _buildPreferencesSection();
      case _SettingsSection.organization:
        return _buildOrganizationSection();
      case _SettingsSection.hardware:
        return SettingsHardwareTab(
          state: widget.state,
          capabilities: _capabilities,
          devices: _hardwareDevices,
          onDevicesChanged: _refreshHardwareOnly,
        );
      case _SettingsSection.policies:
        return _buildPoliciesSection();
      case _SettingsSection.finance:
        return _buildFinanceSection();
      case _SettingsSection.notifications:
        return _buildNotificationsSection();
      case _SettingsSection.system:
        return _buildSystemHealthSection();
    }
  }

  // ─── 1. MY PREFERENCES ──────────────────────────────────────────────────────

  Widget _buildPreferencesSection() {
    final p = widget.state.currentPersona;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CleanCard(
          title: 'Account',
          subtitle: 'Your signed-in identity and workspace access.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 460;
                  final profileRow = Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primaryBlueTint,
                        child: Text(
                          p.initials,
                          style: const TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              '${p.title} · ${p.businessUnitName ?? "Magique Group Holding"}',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                            Text(p.email, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                    ],
                  );
                  final changePinBtn = OutlinedButton.icon(
                    onPressed: _showChangeOwnPinDialog,
                    icon: const Icon(Icons.pin_outlined, size: 16),
                    label: const Text('Change PIN'),
                  );

                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        profileRow,
                        const SizedBox(height: 12),
                        Align(alignment: Alignment.centerLeft, child: changePinBtn),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: profileRow),
                      const SizedBox(width: 12),
                      changePinBtn,
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.state.isSwahili ? 'Lugha ya Mfumo' : 'Interface Language',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.state.isSwahili ? 'Chagua Kiingereza au Kiswahili' : 'Switch between English and Swahili',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  SegmentedButton<AppLanguage>(
                    segments: const [
                      ButtonSegment(value: AppLanguage.english, label: Text('English')),
                      ButtonSegment(value: AppLanguage.swahili, label: Text('Kiswahili')),
                    ],
                    selected: {widget.state.currentLanguage},
                    onSelectionChanged: (s) => widget.state.setLanguage(s.first),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _CleanCard(
          title: 'My Permissions',
          subtitle: 'Effective permissions granted to your role (${p.title}).',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _capabilities.permissions
                .map(
                  (perm) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Text(
                      perm,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  // ─── 2. ORGANIZATION ────────────────────────────────────────────────────────

  Widget _buildOrganizationSection() {
    final canEdit = _capabilities.canManageOrganization;
    final selectedCompanyId = _selectedOrgCompanyId ??
        (widget.state.businessUnits.isNotEmpty ? widget.state.businessUnits.first.id : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CleanCard(
          title: 'Holding Company Profile',
          subtitle: canEdit
              ? 'Master legal entity details used across invoices, receipts, and reports.'
              : 'Read-only company directory details.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _holdingNameCtrl,
                enabled: canEdit,
                decoration: const InputDecoration(labelText: 'Holding Legal Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hqAddressCtrl,
                enabled: canEdit,
                decoration: const InputDecoration(labelText: 'Headquarters Address'),
              ),
              const SizedBox(height: 12),
              ResponsiveGrid(
                desktopColumns: 2,
                tabletColumns: 2,
                mobileColumns: 1,
                spacing: 12,
                runSpacing: 12,
                children: [
                  TextField(
                    controller: _tinCtrl,
                    enabled: canEdit,
                    decoration: const InputDecoration(labelText: 'TIN Number'),
                  ),
                  TextField(
                    controller: _vrnCtrl,
                    enabled: canEdit,
                    decoration: const InputDecoration(labelText: 'VRN Number'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ResponsiveGrid(
                desktopColumns: 2,
                tabletColumns: 2,
                mobileColumns: 1,
                spacing: 12,
                runSpacing: 12,
                children: [
                  TextField(
                    controller: _contactEmailCtrl,
                    enabled: canEdit,
                    decoration: const InputDecoration(labelText: 'Contact Email'),
                  ),
                  TextField(
                    controller: _contactPhoneCtrl,
                    enabled: canEdit,
                    decoration: const InputDecoration(labelText: 'Contact Phone'),
                  ),
                ],
              ),
              if (canEdit) ...[
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _isSavingOrg ? null : _saveOrganizationProfile,
                    child: Text(_isSavingOrg ? 'Saving...' : 'Save Profile'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Subsidiaries
        _CleanCard(
          title: 'Subsidiaries',
          subtitle: 'Operating companies registered under Magique Group.',
          trailing: canEdit
              ? ElevatedButton.icon(
                  onPressed: () => showRegisterCompanyDialog(context, widget.state),
                  icon: const Icon(Icons.add_business_outlined, size: 16),
                  label: const Text('Add Company'),
                )
              : null,
          child: Column(
            children: [
              for (int i = 0; i < widget.state.businessUnits.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlueTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          widget.state.businessUnits[i].code,
                          style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.state.businessUnits[i].name,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${widget.state.businessUnits[i].businessType} · ${widget.state.businessUnits[i].officeLocation}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'TIN: ${widget.state.businessUnits[i].tinNumber ?? "—"}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          if (widget.state.businessUnits[i].vrnNumber != null)
                            Text(
                              'VRN: ${widget.state.businessUnits[i].vrnNumber}',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                        ],
                      ),
                      if (canEdit) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Edit Subsidiary',
                          icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
                          onPressed: () => _showEditBusinessUnitModal(widget.state.businessUnits[i]),
                        ),
                      ],
                    ],
                  ),
                ),
                if (i < widget.state.businessUnits.length - 1) const Divider(height: 1, color: AppColors.borderLight),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Locations & Departments
        if (selectedCompanyId != null)
          _CleanCard(
            title: 'Locations & Departments',
            subtitle: 'Physical branches, warehouses, bars, and departments per company.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: widget.state.businessUnits.any((b) => b.id == selectedCompanyId)
                      ? selectedCompanyId
                      : widget.state.businessUnits.first.id,
                  decoration: const InputDecoration(labelText: 'Select Subsidiary'),
                  items: widget.state.businessUnits
                      .map((b) => DropdownMenuItem(value: b.id, child: Text('${b.code} — ${b.name}')))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _selectedOrgCompanyId = v);
                    _loadCompanyChildren(v);
                  },
                ),
                const SizedBox(height: 16),
                if (_loadingOrgChildren)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Physical Locations', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      if (canEdit)
                        TextButton.icon(
                          onPressed: () => _showAddLocationDialog(selectedCompanyId),
                          icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                          label: const Text('Add Location'),
                        ),
                    ],
                  ),
                  if (_locations.isEmpty)
                    const Text('No locations loaded yet.', style: TextStyle(fontSize: 12.5, color: AppColors.textMuted))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _locations
                          .map((l) => Chip(
                                avatar: const Icon(Icons.place_outlined, size: 15, color: AppColors.primaryBlue),
                                label: Text('${l.name} (${l.locationType})', style: const TextStyle(fontSize: 12)),
                              ))
                          .toList(),
                    ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: AppColors.borderLight),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Departments', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      if (canEdit)
                        TextButton.icon(
                          onPressed: () => _showAddDepartmentDialog(selectedCompanyId),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Add Department'),
                        ),
                    ],
                  ),
                  if (_departments.isEmpty)
                    const Text('No departments loaded yet.', style: TextStyle(fontSize: 12.5, color: AppColors.textMuted))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _departments
                          .map((d) => Chip(
                                label: Text('${d.name} (${d.code})', style: const TextStyle(fontSize: 12)),
                              ))
                          .toList(),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  // ─── 4. POLICIES & SECURITY ─────────────────────────────────────────────────

  Widget _buildPoliciesSection() {
    return _CleanCard(
      title: 'Security & Operational Policies',
      subtitle: 'Live enforcement rules applied across authentication, warehouse custody, bar stock, and billing.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PolicySwitch(
            title: 'Dual-PIN Asset Checkout Handshake',
            subtitle: 'Require both storekeeper and recipient PINs when dispatching high-value gear.',
            value: _policies.requireDualPinCheckout,
            onChanged: (v) => setState(() => _policies = PolicySettingsData(
                  requireDualPinCheckout: v,
                  forceFirstLoginPinRotation: _policies.forceFirstLoginPinRotation,
                  maxLoginAttempts: _policies.maxLoginAttempts,
                  maxPinAttempts: _policies.maxPinAttempts,
                  barAutoRestockAlerts: _policies.barAutoRestockAlerts,
                  barMandatoryBlindAudit: _policies.barMandatoryBlindAudit,
                  enforceCreditLimitHold: _policies.enforceCreditLimitHold,
                )),
          ),
          _PolicySwitch(
            title: 'Force First-Login PIN Setup',
            subtitle: 'Prompt newly activated staff to set a personal 4-digit PIN before accessing modules.',
            value: _policies.forceFirstLoginPinRotation,
            onChanged: (v) => setState(() => _policies = PolicySettingsData(
                  requireDualPinCheckout: _policies.requireDualPinCheckout,
                  forceFirstLoginPinRotation: v,
                  maxLoginAttempts: _policies.maxLoginAttempts,
                  maxPinAttempts: _policies.maxPinAttempts,
                  barAutoRestockAlerts: _policies.barAutoRestockAlerts,
                  barMandatoryBlindAudit: _policies.barMandatoryBlindAudit,
                  enforceCreditLimitHold: _policies.enforceCreditLimitHold,
                )),
          ),
          _PolicySwitch(
            title: 'Bar Low-Stock Auto Alerts',
            subtitle: 'Notify Bar & Store Managers automatically when Front Bar stock hits reorder thresholds.',
            value: _policies.barAutoRestockAlerts,
            onChanged: (v) => setState(() => _policies = PolicySettingsData(
                  requireDualPinCheckout: _policies.requireDualPinCheckout,
                  forceFirstLoginPinRotation: _policies.forceFirstLoginPinRotation,
                  maxLoginAttempts: _policies.maxLoginAttempts,
                  maxPinAttempts: _policies.maxPinAttempts,
                  barAutoRestockAlerts: v,
                  barMandatoryBlindAudit: _policies.barMandatoryBlindAudit,
                  enforceCreditLimitHold: _policies.enforceCreditLimitHold,
                )),
          ),
          _PolicySwitch(
            title: 'Mandatory Blind Bar Audit',
            subtitle: 'Hide expected stock figures during shift-end physical stock counts.',
            value: _policies.barMandatoryBlindAudit,
            onChanged: (v) => setState(() => _policies = PolicySettingsData(
                  requireDualPinCheckout: _policies.requireDualPinCheckout,
                  forceFirstLoginPinRotation: _policies.forceFirstLoginPinRotation,
                  maxLoginAttempts: _policies.maxLoginAttempts,
                  maxPinAttempts: _policies.maxPinAttempts,
                  barAutoRestockAlerts: _policies.barAutoRestockAlerts,
                  barMandatoryBlindAudit: v,
                  enforceCreditLimitHold: _policies.enforceCreditLimitHold,
                )),
          ),
          _PolicySwitch(
            title: 'Enforce Client Credit Limit Hold',
            subtitle: 'Block new Tax Invoices when a corporate client exceeds their approved credit ceiling.',
            value: _policies.enforceCreditLimitHold,
            onChanged: (v) => setState(() => _policies = PolicySettingsData(
                  requireDualPinCheckout: _policies.requireDualPinCheckout,
                  forceFirstLoginPinRotation: _policies.forceFirstLoginPinRotation,
                  maxLoginAttempts: _policies.maxLoginAttempts,
                  maxPinAttempts: _policies.maxPinAttempts,
                  barAutoRestockAlerts: _policies.barAutoRestockAlerts,
                  barMandatoryBlindAudit: _policies.barMandatoryBlindAudit,
                  enforceCreditLimitHold: v,
                )),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _policies.maxLoginAttempts.clamp(3, 10),
                  decoration: const InputDecoration(labelText: 'Max Failed Logins Before Lock'),
                  items: [3, 4, 5, 6, 8, 10].map((v) => DropdownMenuItem(value: v, child: Text('$v attempts'))).toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _policies = PolicySettingsData(
                          requireDualPinCheckout: _policies.requireDualPinCheckout,
                          forceFirstLoginPinRotation: _policies.forceFirstLoginPinRotation,
                          maxLoginAttempts: v,
                          maxPinAttempts: _policies.maxPinAttempts,
                          barAutoRestockAlerts: _policies.barAutoRestockAlerts,
                          barMandatoryBlindAudit: _policies.barMandatoryBlindAudit,
                          enforceCreditLimitHold: _policies.enforceCreditLimitHold,
                        ));
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _policies.maxPinAttempts.clamp(2, 6),
                  decoration: const InputDecoration(labelText: 'Max Failed PIN Attempts'),
                  items: [2, 3, 4, 5, 6].map((v) => DropdownMenuItem(value: v, child: Text('$v attempts'))).toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _policies = PolicySettingsData(
                          requireDualPinCheckout: _policies.requireDualPinCheckout,
                          forceFirstLoginPinRotation: _policies.forceFirstLoginPinRotation,
                          maxLoginAttempts: _policies.maxLoginAttempts,
                          maxPinAttempts: v,
                          barAutoRestockAlerts: _policies.barAutoRestockAlerts,
                          barMandatoryBlindAudit: _policies.barMandatoryBlindAudit,
                          enforceCreditLimitHold: _policies.enforceCreditLimitHold,
                        ));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _savePoliciesWithStepUp,
              icon: const Icon(Icons.verified_user_outlined, size: 16),
              label: const Text('Save Security Policies'),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 5. FINANCE & TAX ───────────────────────────────────────────────────────

  Widget _buildFinanceSection() {
    final sw = widget.state.isSwahili;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Tax & Currency Defaults
        _CleanCard(
          title: sw ? 'Vigezo vya Kodi na Sarafu' : 'Tax & Billing Defaults',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _vatCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Default VAT (%)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _paymentTermsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Payment Terms (Days)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: ['TZS', 'USD', 'KES', 'EUR'].contains(_financeCurrency) ? _financeCurrency : 'TZS',
                      decoration: const InputDecoration(labelText: 'Base Currency'),
                      items: const [
                        DropdownMenuItem(value: 'TZS', child: Text('TZS')),
                        DropdownMenuItem(value: 'USD', child: Text('USD')),
                        DropdownMenuItem(value: 'KES', child: Text('KES')),
                        DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                      ],
                      onChanged: (v) => setState(() => _financeCurrency = v ?? 'TZS'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _PolicySwitch(
                title: 'TRA EFD Fiscal Receipt Mode',
                value: _traEfdEnabled,
                onChanged: (v) => setState(() => _traEfdEnabled = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 2. Document Template Visual Studio
        _CleanCard(
          title: sw ? 'Muundo wa Nyaraka (Templates)' : 'Document & Invoice Template Studio',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  _buildTemplateChoiceCard(
                    id: 'corporate',
                    label: 'Corporate Executive',
                    badge: 'Standard',
                    icon: Icons.business_center_rounded,
                    isSelected: _invoiceTemplateStyle == 'corporate',
                    onTap: () => setState(() => _invoiceTemplateStyle = 'corporate'),
                  ),
                  _buildTemplateChoiceCard(
                    id: 'minimalist',
                    label: 'Minimalist Classic',
                    badge: 'High Legibility',
                    icon: Icons.menu_book_rounded,
                    isSelected: _invoiceTemplateStyle == 'minimalist',
                    onTap: () => setState(() => _invoiceTemplateStyle = 'minimalist'),
                  ),
                  _buildTemplateChoiceCard(
                    id: 'industrial',
                    label: 'Industrial Logistics',
                    badge: 'Waybill & Gate Pass',
                    icon: Icons.local_shipping_rounded,
                    isSelected: _invoiceTemplateStyle == 'industrial',
                    onTap: () => setState(() => _invoiceTemplateStyle = 'industrial'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _invoiceFooterCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: sw ? 'Ujumbe wa Chini ya Ankara (Footer Note)' : 'Invoice & Quotation Footer Note',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 3. Official Bank & Digital Payment Channels
        _CleanCard(
          title: sw ? 'Akaunti za Benki na Lipa Namba' : 'Bank Disbursement & Digital Payment Details',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ResponsiveGrid(
                desktopColumns: 2,
                tabletColumns: 2,
                mobileColumns: 1,
                spacing: 12,
                runSpacing: 12,
                children: [
                  TextField(
                    controller: _bankNameCtrl,
                    decoration: InputDecoration(labelText: sw ? 'Jina la Benki' : 'Bank Name'),
                  ),
                  TextField(
                    controller: _bankAccountNameCtrl,
                    decoration: InputDecoration(labelText: sw ? 'Jina la Akaunti' : 'Account Name'),
                  ),
                  TextField(
                    controller: _bankAccountNumberCtrl,
                    decoration: InputDecoration(labelText: sw ? 'Namba ya Akaunti' : 'Account Number'),
                  ),
                  TextField(
                    controller: _bankSwiftCtrl,
                    decoration: InputDecoration(labelText: sw ? 'SWIFT / BIC Code' : 'SWIFT / BIC Code'),
                  ),
                  TextField(
                    controller: _bankBranchCtrl,
                    decoration: InputDecoration(labelText: sw ? 'Tawi la Benki' : 'Bank Branch'),
                  ),
                  TextField(
                    controller: _lipaNambaCtrl,
                    decoration: InputDecoration(labelText: sw ? 'Lipa Namba (M-Pesa / Tigo Pesa)' : 'Lipa Namba / Mobile Paybill'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 4. Quotation & Equipment Delivery Note Policy
        _CleanCard(
          title: sw ? 'Vigezo vya Quotation na Delivery Note' : 'Quotation & Equipment Delivery Note Policy',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _quotationDaysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: sw ? 'Uhalali wa Quotation (Siku)' : 'Quotation Validity (Days)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _deliveryDisclaimerCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: sw ? 'Mkataba wa Makabidhiano ya Vifaa (Delivery Disclaimer)' : 'Equipment Handover & Gate Pass Disclaimer',
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _saveFinanceWithStepUp,
                  icon: const Icon(Icons.verified_user_outlined, size: 16),
                  label: Text(sw ? 'Hifadhi Vigezo vya Fedha na Nyaraka' : 'Save Document & Finance Settings'),
                ),
              ),
            ],
          ),
        ),
        if (_finance.codeSequences.isNotEmpty) ...[
          const SizedBox(height: 20),
          _CleanCard(
            title: 'Official Code Sequences',
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _finance.codeSequences
                  .map(
                    (seq) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(seq.prefix, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('Next: ${seq.nextPreview}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTemplateChoiceCard({
    required String id,
    required String label,
    required String badge,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.radiusMd,
      child: Container(
        width: 190,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryBlueTint : Colors.white,
          borderRadius: AppRadius.radiusMd,
          border: Border.all(
            color: isSelected ? AppColors.primaryBlue : AppColors.borderLight,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 20, color: isSelected ? AppColors.primaryBlue : AppColors.textMuted),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? AppColors.primaryBlue : AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? AppColors.primaryBlue : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 6. NOTIFICATIONS ───────────────────────────────────────────────────────

  Widget _buildNotificationsSection() {
    return _CleanCard(
      title: 'Notification Channels',
      subtitle: 'Configure real-time alerts, SMTP email delivery, and external webhooks.',
      trailing: OutlinedButton.icon(
        onPressed: _isSendingTestAlert ? null : _sendTestAlert,
        icon: const Icon(Icons.send_outlined, size: 15),
        label: Text(_isSendingTestAlert ? 'Sending...' : 'Send Test Alert'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PolicySwitch(
            title: 'Real-Time Live Push (SSE)',
            subtitle: 'Deliver instant alerts to signed-in workstations over PostgreSQL SSE.',
            value: _sseEnabled,
            onChanged: (v) => setState(() => _sseEnabled = v),
          ),
          _PolicySwitch(
            title: 'Email Alerts (SMTP)',
            subtitle: 'Send daily digests and critical security notifications via email.',
            value: _emailEnabled,
            onChanged: (v) => setState(() => _emailEnabled = v),
          ),
          if (_emailEnabled) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: _smtpHostCtrl, decoration: const InputDecoration(labelText: 'SMTP Host'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _smtpFromCtrl, decoration: const InputDecoration(labelText: 'Sender Email'))),
              ],
            ),
            const SizedBox(height: 8),
          ],
          _PolicySwitch(
            title: 'Webhook Dispatch',
            subtitle: _notifications.hasWebhookUrl
                ? 'Webhook URL is configured. Enter a new URL below to rotate it.'
                : 'POST JSON events to Slack, Teams, or WhatsApp gateway.',
            value: _webhookEnabled,
            onChanged: (v) => setState(() => _webhookEnabled = v),
          ),
          if (_webhookEnabled) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _webhookUrlCtrl,
              decoration: InputDecoration(
                labelText: 'Webhook URL',
                hintText: _notifications.hasWebhookUrl ? '•••••••• (configured — leave blank to keep)' : 'https://hooks.example.com/...',
              ),
            ),
          ],
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _isSavingNotifications ? null : _saveNotificationChannels,
              child: Text(_isSavingNotifications ? 'Saving...' : 'Save Channels'),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 7. OFFLINE & SYNC ──────────────────────────────────────────────────────

  Widget _buildSystemHealthSection() {
    final queue = OfflineSyncQueue();
    final pendingOps = queue.pendingOperations;
    final pendingCount = queue.pendingCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CleanCard(
          title: 'Offline Sync Queue',
          subtitle: 'Field dispatches and check-ins queued while working offline.',
          trailing: OutlinedButton.icon(
            onPressed: _isSyncingOffline ? null : _syncOfflineQueueNow,
            icon: _isSyncingOffline
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync_rounded, size: 16),
            label: Text(_isSyncingOffline ? 'Syncing...' : 'Sync Now'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    pendingCount == 0 ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                    size: 20,
                    color: pendingCount == 0 ? AppColors.successGreen : AppColors.warningAmber,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      pendingCount == 0
                          ? 'All offline operations are synced and up to date.'
                          : '$pendingCount operation(s) waiting to upload.',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                    ),
                  ),
                  Text(
                    '$pendingCount pending',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: pendingCount == 0 ? AppColors.successGreen : AppColors.warningAmber,
                    ),
                  ),
                ],
              ),
              if (pendingOps.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderLight),
                for (final op in pendingOps)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${op.type.name.toUpperCase()} · ${op.payload['assetTagOrCode'] ?? op.id}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          op.timestamp.toString().split('.').first,
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _CleanCard(
          title: 'Enterprise System & Architecture Information',
          subtitle: 'Verified software build, deployment channel, and active enterprise services.',
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.successGreen.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle_outline, size: 14, color: AppColors.successGreen),
                SizedBox(width: 5),
                Text(
                  'OPERATIONAL',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.successGreen, letterSpacing: 0.5),
                ),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildVersionRow('Release Version', AppVersion.version, isHighlight: true),
              const Divider(height: 18, color: AppColors.borderLight),
              _buildVersionRow('Build Number', '${AppVersion.build} (Production Release)'),
              const Divider(height: 18, color: AppColors.borderLight),
              _buildVersionRow('Software Edition', AppVersion.edition),
              const Divider(height: 18, color: AppColors.borderLight),
              _buildVersionRow('Target Framework', '.NET 10.0 + Flutter Web CanvasKit'),
              const Divider(height: 18, color: AppColors.borderLight),
              _buildVersionRow('Connected API Endpoint', ApiService.baseUrl),
              const Divider(height: 18, color: AppColors.borderLight),
              _buildVersionRow('Media & Photos Storage', 'Cloudflare R2 (https://magique-media.joberthix.xyz)'),
              const Divider(height: 18, color: AppColors.borderLight),
              _buildVersionRow('Database Cluster', 'PostgreSQL 16 Flexible Server (Zero Data Loss)'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVersionRow(String label, String value, {bool isHighlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 190,
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w600,
              color: isHighlight ? AppColors.primaryBlue : AppColors.textPrimary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _CleanCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  const _CleanCard({
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stackHeader = trailing != null && constraints.maxWidth < 460;
              final titleBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ],
                ],
              );

              if (stackHeader) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleBlock,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerLeft, child: trailing!),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: titleBlock),
                  if (trailing != null) ...[
                    const SizedBox(width: 12),
                    trailing!,
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _PolicySwitch extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PolicySwitch({
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(subtitle!, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
