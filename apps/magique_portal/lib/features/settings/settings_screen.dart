import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/constants/app_version.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/models/settings_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/offline_sync_queue.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/magique_ui.dart';
import 'settings_hardware_tab.dart';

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
  Map<String, dynamic>? _serverSyncStatus;
  Map<String, dynamic>? _serverSyncFailures;
  bool _isTriggeringServerSync = false;

  // Technical Setup collapsed toggles
  bool _showOrgTechnical = false;
  bool _showFinanceTechnical = false;
  bool _showNotificationsTechnical = false;
  bool _showSystemTechnical = false;

  late SettingsCapabilities _capabilities;
  OrganizationProfileData _org = const OrganizationProfileData();
  PolicySettingsData _policies = const PolicySettingsData();
  FinanceSettingsData _finance = const FinanceSettingsData();
  NotificationSettingsData _notifications = const NotificationSettingsData();
  List<HardwareDeviceRecord> _hardwareDevices = const [];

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
      _NavItem(_SettingsSection.preferences, sw ? 'Akaunti' : 'Account', Icons.person_outline_rounded),
      _NavItem(_SettingsSection.organization, sw ? 'Kampuni' : 'Company', Icons.business_outlined),
      if (_capabilities.canAccessHardwareSection)
        _NavItem(_SettingsSection.hardware, sw ? 'Vifaa' : 'Hardware', Icons.print_outlined),
      if (_capabilities.canManageSecurityPolicies)
        _NavItem(_SettingsSection.policies, sw ? 'Usalama' : 'Security', Icons.shield_outlined),
      if (_capabilities.canManageFinance)
        _NavItem(_SettingsSection.finance, sw ? 'Fedha' : 'Finance', Icons.receipt_long_outlined),
      if (_capabilities.canManageNotifications)
        _NavItem(_SettingsSection.notifications, sw ? 'Arifa' : 'Alerts', Icons.notifications_none_rounded),
      _NavItem(_SettingsSection.system, sw ? 'Usawazishaji' : 'Sync', Icons.cloud_sync_outlined),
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
      ApiService.fetchSyncStatus(),
      ApiService.fetchSyncFailures(),
    ]);

    if (!mounted) return;
    final settingsJson = results[0] as Map<String, dynamic>?;
    final hwList = results[1] as List<Map<String, dynamic>>?;
    final syncStatusJson = results[2] as Map<String, dynamic>?;
    final syncFailuresJson = results[3] as Map<String, dynamic>?;

    setState(() {
      _serverSyncStatus = syncStatusJson;
      _serverSyncFailures = syncFailuresJson;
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
    final sw = widget.state.isSwahili;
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
      _showSnack(sw ? 'Kampuni imehifadhiwa' : 'Company saved');
    } else {
      _showSnack(res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Save failed'), isError: true);
    }
  }

  Future<void> _savePoliciesWithStepUp() async {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final result = await MagiqueStepUpPinDialog.show<PolicySettingsData>(
      context: context,
      title: sw ? 'Hifadhi Sera' : 'Save Rules',
      isSwahili: sw,
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        s.settingsPolicyDualPin: _policies.requireDualPinCheckout ? (sw ? 'Ndiyo' : 'Yes') : (sw ? 'Hapana' : 'No'),
        sw ? 'Kikomo Kuingia' : 'Max Logins': '${_policies.maxLoginAttempts}',
        sw ? 'Kikomo PIN' : 'Max PINs': '${_policies.maxPinAttempts}',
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
        return StepUpAuthOutcome(success: false, error: res['error']?.toString() ?? s.pinInvalidMsg);
      },
    );

    if (result != null && mounted) {
      setState(() => _policies = result);
      _showSnack(sw ? 'Sera zimehifadhiwa' : 'Rules saved');
    }
  }

  Future<void> _saveFinanceWithStepUp() async {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final vat = double.tryParse(_vatCtrl.text.trim()) ?? _finance.defaultVatPercent;
    final terms = int.tryParse(_paymentTermsCtrl.text.trim()) ?? _finance.defaultPaymentTermsDays;

    final result = await MagiqueStepUpPinDialog.show<FinanceSettingsData>(
      context: context,
      title: sw ? 'Hifadhi Fedha' : 'Save Finance',
      isSwahili: sw,
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        'VAT': '${vat.toStringAsFixed(1)}%',
        s.settingsLabelCurrency: _financeCurrency,
        'TRA EFD': _traEfdEnabled ? (sw ? 'Imewashwa' : 'On') : (sw ? 'Imezimwa' : 'Off'),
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
        return StepUpAuthOutcome(success: false, error: res['error']?.toString() ?? s.pinInvalidMsg);
      },
    );

    if (result != null && mounted) {
      setState(() {
        _finance = result;
        _syncControllersFromModels();
      });
      _showSnack(sw ? 'Fedha zimehifadhiwa' : 'Finance saved');
    }
  }

  Future<void> _saveNotificationChannels() async {
    final sw = widget.state.isSwahili;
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
      _showSnack(sw ? 'Arifa zimehifadhiwa' : 'Alerts saved');
    } else {
      _showSnack(res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Save failed'), isError: true);
    }
  }

  Future<void> _sendTestAlert() async {
    final sw = widget.state.isSwahili;
    setState(() => _isSendingTestAlert = true);
    final res = await ApiService.sendTestNotification();
    if (!mounted) return;
    setState(() => _isSendingTestAlert = false);
    if (res['success'] == true) {
      _showSnack(sw ? 'Arifa imetumwa' : 'Test alert sent');
      widget.state.syncNotificationsFromApi();
    } else {
      _showSnack(res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Send failed'), isError: true);
    }
  }

  Future<void> _syncOfflineQueueNow() async {
    final sw = widget.state.isSwahili;
    setState(() => _isSyncingOffline = true);
    final synced = await OfflineSyncQueue().processSyncQueue();
    if (!mounted) return;
    setState(() => _isSyncingOffline = false);
    _showSnack(
      synced > 0
          ? (sw ? 'Zimesawazishwa $synced' : 'Synced $synced items')
          : (sw ? 'Zote zimesawazishwa' : 'All synced'),
    );
  }

  Future<void> _refreshServerSync() async {
    final results = await Future.wait<dynamic>([
      ApiService.fetchSyncStatus(),
      ApiService.fetchSyncFailures(),
    ]);
    if (!mounted) return;
    setState(() {
      _serverSyncStatus = results[0] as Map<String, dynamic>?;
      _serverSyncFailures = results[1] as Map<String, dynamic>?;
    });
  }

  Future<void> _retryServerSyncFailures() async {
    final sw = widget.state.isSwahili;
    setState(() => _isTriggeringServerSync = true);
    final res = await ApiService.retrySyncFailures();
    await _refreshServerSync();
    if (!mounted) return;
    setState(() => _isTriggeringServerSync = false);
    if (res['success'] == true) {
      _showSnack(sw ? 'Miamala iliyoshindikana imewekwa tena kwenye foleni.' : 'Failed sync events queued for retry.');
    } else {
      _showSnack(res['error']?.toString() ?? (sw ? 'Imeshindwa kurudia sync.' : 'Retry failed.'), isError: true);
    }
  }

  Future<void> _triggerServerSyncNow() async {
    final sw = widget.state.isSwahili;
    setState(() => _isTriggeringServerSync = true);
    final res = await ApiService.triggerSyncNow();
    await _refreshServerSync();
    if (!mounted) return;
    setState(() => _isTriggeringServerSync = false);
    if (res['success'] == true && res['succeeded'] == true) {
      _showSnack(sw ? 'Usawazishaji wa server umekamilika.' : 'Server sync cycle completed.');
    } else {
      _showSnack(res['error']?.toString() ?? (sw ? 'Sync haijaweza kukamilika.' : 'Server sync unavailable.'), isError: true);
    }
  }

  // ─── BILINGUAL MODALS ───────────────────────────────────────────────────────

  void _showChangeOwnPinDialog() {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    bool usePassword = false;
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(sw ? 'Badili PIN' : 'Change PIN', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: usePassword,
                    title: Text(sw ? 'Tumia nenosiri la akaunti' : 'Use account password'),
                    onChanged: saving ? null : (v) => setDlg(() => usePassword = v ?? false),
                  ),
                  if (usePassword)
                    TextField(
                      controller: passwordCtrl,
                      obscureText: true,
                      decoration: InputDecoration(labelText: sw ? 'Nenosiri la Sasa' : 'Current password'),
                    )
                  else
                    TextField(
                      controller: oldCtrl,
                      obscureText: true,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(labelText: sw ? 'PIN ya Sasa (4 au 6)' : 'Current PIN (4 or 6 digits)', counterText: ''),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: newCtrl,
                    obscureText: true,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(labelText: sw ? 'PIN Mpya' : 'New PIN', counterText: ''),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmCtrl,
                    obscureText: true,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(labelText: sw ? 'Rudia PIN' : 'Confirm PIN', counterText: ''),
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
            TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: Text(s.cancelLabel)),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final n = newCtrl.text.trim();
                      if (usePassword ? passwordCtrl.text.isEmpty : ![4, 6].contains(oldCtrl.text.trim().length)) {
                        setDlg(() => err = sw ? 'Thibitisha PIN au nenosiri la sasa' : 'Enter your current PIN or password');
                        return;
                      }
                      if (n.length != 4 || int.tryParse(n) == null) {
                        setDlg(() => err = sw ? 'Weka tarakimu 4' : 'Enter 4 digits');
                        return;
                      }
                      if (n != confirmCtrl.text.trim()) {
                        setDlg(() => err = sw ? 'PIN hazifanani' : 'PINs do not match');
                        return;
                      }
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      final res = await ApiService.changePin(
                        oldPin: usePassword ? null : oldCtrl.text.trim(),
                        currentPassword: usePassword ? passwordCtrl.text : null,
                        newPin: n,
                      );
                      if (!ctx.mounted) return;
                      if (res['success'] == true) {
                        Navigator.of(ctx).pop();
                        _showSnack(sw ? 'PIN imebadilishwa' : 'PIN updated');
                      } else {
                        setDlg(() {
                          saving = false;
                          err = res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Update failed');
                        });
                      }
                    },
              child: Text(saving ? '...' : s.saveLabel),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      oldCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
      passwordCtrl.dispose();
    });
  }

  List<BusinessUnit> get companies => widget.state.currentPersona.isGroupOwner
      ? widget.state.managedCompanies : widget.state.businessUnits;

  Future<void> _ownerAction(BusinessUnit company,String action,bool sw) async {
    var pin='';
    final label=sw?{'delete':'Futa','archive':'Hifadhi','restore':'Rejesha','lock':'Funga'}[action]!:action;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('$label · ${company.name}'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        if(action=='delete') Text(sw?'Ikiwa ina rekodi, kampuni itahifadhiwa.':'A company with linked records will be archived.'),
        TextField(obscureText:true,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'PIN'),onChanged:(v)=>pin=v),
      ]),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(sw?'Ghairi':'Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(label)),
      ]));
    if(ok!=true || pin.isEmpty || !mounted)return;
    try {
      final result=await ApiService.companyAction(company.id,action,pin);
      if(!mounted)return;
      if(_selectedOrgCompanyId==company.id) setState(()=>_selectedOrgCompanyId=null);
      await widget.state.syncAllLiveDataFromApi();
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(sw?
        {'archive':'Imehifadhiwa','delete':'Imefutwa','restore':'Imerejeshwa','lock':'Imefungwa'}[result]!: 'Completed · $result')));
    } catch(e){
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));
    }
  }

  void _showEditBusinessUnitModal(BusinessUnit bu) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final nameCtrl = TextEditingController(text: bu.name);
    final typeCtrl = TextEditingController(text: bu.businessType);
    final locCtrl = TextEditingController(text: bu.officeLocation);
    final tinCtrl = TextEditingController(text: bu.tinNumber ?? '');
    final vrnCtrl = TextEditingController(text: bu.vrnNumber ?? '');
    String currency = bu.currency;
    bool saving = false;
    String? err;

    int step = 0;
    MagiqueFormPanel.show<void>(
      context: context,
      width: 520,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Hariri ${bu.code}' : 'Edit ${bu.code}',
          subtitle: bu.name,
          icon: Icons.business_rounded,
          steps: sw ? const ['Taarifa za Kampuni', 'Kodi & Sarafu', 'Tayari'] : const ['Company Info', 'Tax & Currency', 'Done'],
          currentStep: step,
          errorMessage: err,
          isSubmitting: saving,
          submitLabel: s.saveLabel,
          onClose: () => Navigator.of(ctx).pop(),
          onBack: () => setDlg(() => step = (step - 1).clamp(0, 2)),
          onStepTap: (i) => setDlg(() => step = i),
          onNext: () {
            if (nameCtrl.text.trim().isEmpty) {
              setDlg(() => err = sw ? 'Weka jina la kampuni.' : 'Enter company name.');
              return;
            }
            setDlg(() {
              err = null;
              step = 1;
            });
          },
          onSubmit: () async {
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
              await widget.state.syncAllLiveDataFromApi();
              setDlg(() {
                saving = false;
                step = 2;
              });
              _showSnack('${bu.code} ${sw ? "imehifadhiwa" : "updated"}');
            } else {
              setDlg(() {
                saving = false;
                err = res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Update failed');
              });
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(controller: nameCtrl, decoration: InputDecoration(labelText: s.settingsLabelOperatingCompany, border: const OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: typeCtrl, decoration: InputDecoration(labelText: sw ? 'Sekta' : 'Sector', border: const OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: locCtrl, decoration: InputDecoration(labelText: sw ? 'Mahali' : 'Location', border: const OutlineInputBorder())),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: TextField(controller: tinCtrl, decoration: InputDecoration(labelText: s.settingsLabelTIN, border: const OutlineInputBorder()))),
                            const SizedBox(width: 12),
                            Expanded(child: TextField(controller: vrnCtrl, decoration: InputDecoration(labelText: s.settingsLabelVRN, border: const OutlineInputBorder()))),
                          ],
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: ['TZS', 'USD', 'KES', 'EUR'].contains(currency) ? currency : 'TZS',
                          decoration: InputDecoration(labelText: s.settingsLabelCurrency, border: const OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(value: 'TZS', child: Text('TZS')),
                            DropdownMenuItem(value: 'USD', child: Text('USD')),
                            DropdownMenuItem(value: 'KES', child: Text('KES')),
                            DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                          ],
                          onChanged: (v) => setDlg(() => currency = v ?? 'TZS'),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Kampuni Imesasishwa!' : 'Company Updated!',
                      summaryItems: [
                        MapEntry(sw ? 'Kampuni' : 'Company', nameCtrl.text.trim()),
                        MapEntry(sw ? 'Sarafu' : 'Currency', currency),
                      ],
                    ),
        ),
      ),
    );
  }

  void _showAddLocationDialog(String buId) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    String locType = 'Warehouse';
    bool saving = false;
    String? err;
    int step = 0;

    MagiqueFormPanel.show<void>(
      context: context,
      width: 500,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Ongeza Eneo / Tawi' : 'Add Place / Branch',
          icon: Icons.location_on_outlined,
          steps: sw ? const ['Aina & Kifupi', 'Jina & Anwani', 'Tayari'] : const ['Type & Code', 'Name & Address', 'Done'],
          currentStep: step,
          errorMessage: err,
          isSubmitting: saving,
          submitLabel: s.saveLabel,
          onClose: () => Navigator.of(ctx).pop(),
          onBack: () => setDlg(() => step = (step - 1).clamp(0, 2)),
          onStepTap: (i) => setDlg(() => step = i),
          onNext: () {
            if (codeCtrl.text.trim().isEmpty) {
              setDlg(() => err = sw ? 'Weka kifupi (mf. WH-02).' : 'Enter code (e.g. WH-02).');
              return;
            }
            setDlg(() {
              err = null;
              step = 1;
            });
          },
          onSubmit: () async {
            if (nameCtrl.text.trim().isEmpty) {
              setDlg(() => err = sw ? 'Weka jina la eneo.' : 'Enter place name.');
              return;
            }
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
              _loadCompanyChildren(buId);
              setDlg(() {
                saving = false;
                step = 2;
              });
              _showSnack(sw ? 'Eneo limeongezwa' : 'Place added');
            } else {
              setDlg(() {
                saving = false;
                err = res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Failed');
              });
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(controller: codeCtrl, decoration: InputDecoration(labelText: sw ? 'Kifupi *' : 'Code *', hintText: 'WH-02', border: const OutlineInputBorder())),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: locType,
                      decoration: InputDecoration(labelText: sw ? 'Aina ya Eneo' : 'Type', border: const OutlineInputBorder()),
                      items: [
                        DropdownMenuItem(value: 'HeadOffice', child: Text(sw ? 'Ofisi Kuu' : 'Head Office')),
                        DropdownMenuItem(value: 'Branch', child: Text(sw ? 'Tawi' : 'Branch')),
                        DropdownMenuItem(value: 'Warehouse', child: Text(sw ? 'Stoo' : 'Store')),
                        DropdownMenuItem(value: 'Studio', child: Text(sw ? 'Studio' : 'Studio')),
                        DropdownMenuItem(value: 'Bar', child: Text(sw ? 'Baa / Ukumbi' : 'Bar / Lounge')),
                        DropdownMenuItem(value: 'Venue', child: Text(sw ? 'Ukumbi' : 'Venue')),
                      ],
                      onChanged: (v) => setDlg(() => locType = v ?? 'Warehouse'),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(controller: nameCtrl, decoration: InputDecoration(labelText: sw ? 'Jina la Eneo *' : 'Name *', border: const OutlineInputBorder())),
                        const SizedBox(height: 12),
                        TextField(controller: addrCtrl, decoration: InputDecoration(labelText: sw ? 'Anwani' : 'Address', border: const OutlineInputBorder())),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Eneo Limeongezwa!' : 'Place Added!',
                      summaryItems: [
                        MapEntry(sw ? 'Kifupi' : 'Code', codeCtrl.text.trim()),
                        MapEntry(sw ? 'Jina' : 'Name', nameCtrl.text.trim()),
                      ],
                    ),
        ),
      ),
    );
  }

  void _showAddDepartmentDialog(String buId) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    bool saving = false;
    String? err;
    int step = 0;

    MagiqueFormPanel.show<void>(
      context: context,
      width: 480,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Ongeza Idara' : 'Add Department',
          icon: Icons.groups_outlined,
          steps: sw ? const ['Taarifa za Idara', 'Thibitisha', 'Tayari'] : const ['Details', 'Confirm', 'Done'],
          currentStep: step,
          errorMessage: err,
          isSubmitting: saving,
          submitLabel: s.saveLabel,
          onClose: () => Navigator.of(ctx).pop(),
          onBack: () => setDlg(() => step = (step - 1).clamp(0, 2)),
          onStepTap: (i) => setDlg(() => step = i),
          onNext: () {
            if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
              setDlg(() => err = sw ? 'Weka kifupi na jina la idara.' : 'Enter code and name.');
              return;
            }
            setDlg(() {
              err = null;
              step = 1;
            });
          },
          onSubmit: () async {
            setDlg(() {
              saving = true;
              err = null;
            });
            final res = await ApiService.createDepartment(
              businessUnitId: buId,
              code: codeCtrl.text.trim(),
              name: nameCtrl.text.trim(),
            );
            if (!ctx.mounted) return;
            if (res['success'] == true) {
              _loadCompanyChildren(buId);
              setDlg(() {
                saving = false;
                step = 2;
              });
              _showSnack(sw ? 'Idara imeongezwa' : 'Department added');
            } else {
              setDlg(() {
                saving = false;
                err = res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Failed');
              });
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(controller: codeCtrl, decoration: InputDecoration(labelText: sw ? 'Kifupi *' : 'Code *', hintText: 'OPS', border: const OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: nameCtrl, decoration: InputDecoration(labelText: sw ? 'Jina la Idara *' : 'Department Name *', border: const OutlineInputBorder())),
                  ],
                )
              : step == 1
                  ? Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('${sw ? "Kifupi" : "Code"}: ${codeCtrl.text.trim()}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text('${sw ? "Idara" : "Department"}: ${nameCtrl.text.trim()}'),
                        ],
                      ),
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Idara Imeongezwa!' : 'Department Added!',
                      summaryItems: [
                        MapEntry(sw ? 'Kifupi' : 'Code', codeCtrl.text.trim()),
                        MapEntry(sw ? 'Jina' : 'Name', nameCtrl.text.trim()),
                      ],
                    ),
        ),
      ),
    );
  }

  // ─── BUILD ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final navItems = _visibleNavItems();
    final isWide = MediaQuery.of(context).size.width >= 860;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 28 : 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.settingsTitle,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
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
          const SizedBox(height: 18),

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
                    width: 200,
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
                  const SizedBox(width: 24),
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

  // ─── 1. ACCOUNT ─────────────────────────────────────────────────────────────

  Widget _buildPreferencesSection() {
    final sw = widget.state.isSwahili;
    final p = widget.state.currentPersona;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CleanCard(
          title: sw ? 'Wasifu' : 'Profile',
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
                              p.title,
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
                    label: Text(sw ? 'Badili PIN' : 'Change PIN'),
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
              const SizedBox(height: 18),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    sw ? 'Lugha' : 'Language',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  SegmentedButton<AppLanguage>(
                    segments: const [
                      ButtonSegment(value: AppLanguage.english, label: Text('English')),
                      ButtonSegment(value: AppLanguage.swahili, label: Text('Kiswahili')),
                    ],
                    selected: {widget.state.currentLanguage},
                    onSelectionChanged: (sel) => widget.state.setLanguage(sel.first),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _CleanCard(
          title: sw ? 'Ruhusa Zangu' : 'My Access',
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

  // ─── 2. COMPANY ─────────────────────────────────────────────────────────────

  Widget _buildOrganizationSection() {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final canEdit = _capabilities.canManageOrganization;
    final selectedCompanyId = _selectedOrgCompanyId ??
        (widget.state.businessUnits.isNotEmpty ? widget.state.businessUnits.first.id : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CleanCard(
          title: s.settingsCardCompany,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _holdingNameCtrl,
                enabled: canEdit,
                decoration: InputDecoration(labelText: s.settingsLabelOperatingCompany),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hqAddressCtrl,
                enabled: canEdit,
                decoration: InputDecoration(labelText: s.settingsLabelHQ),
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
                    decoration: InputDecoration(labelText: sw ? 'Barua Pepe' : 'Email'),
                  ),
                  TextField(
                    controller: _contactPhoneCtrl,
                    enabled: canEdit,
                    decoration: InputDecoration(labelText: sw ? 'Simu' : 'Phone'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  s.technicalSetup,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                ),
                value: _showOrgTechnical,
                onChanged: (v) => setState(() => _showOrgTechnical = v),
              ),
              if (_showOrgTechnical) ...[
                const SizedBox(height: 8),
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
                      decoration: InputDecoration(labelText: s.settingsLabelTIN),
                    ),
                    TextField(
                      controller: _vrnCtrl,
                      enabled: canEdit,
                      decoration: InputDecoration(labelText: s.settingsLabelVRN),
                    ),
                  ],
                ),
              ],
              if (canEdit) ...[
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _isSavingOrg ? null : _saveOrganizationProfile,
                    child: Text(_isSavingOrg ? '...' : s.saveLabel),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        _CleanCard(
          title: sw ? 'Matawi' : 'Companies',
          trailing: canEdit
              ? ElevatedButton.icon(
                  onPressed: () => showRegisterCompanyDialog(context, widget.state),
                  icon: const Icon(Icons.add_business_outlined, size: 16),
                  label: Text(s.btnRegisterNewCompany),
                )
              : null,
          child: Column(
            children: [
              for (int i = 0; i < companies.length; i++) ...[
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
                          companies[i].code,
                          style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              companies[i].name,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              companies[i].isActive ? companies[i].officeLocation : (sw?'Imefungwa / Imehifadhiwa':'Locked / Archived'),
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      if (widget.state.currentPersona.isGroupOwner)
                        PopupMenuButton<String>(
                          tooltip:sw?'Simamia kampuni':'Manage company',
                          onSelected:(action)=>_ownerAction(companies[i],action,sw),
                          itemBuilder:(_)=>[
                            if(companies[i].isActive)
                              PopupMenuItem(value:'lock',child:Text(sw?'Funga':'Lock'))
                            else PopupMenuItem(value:'restore',child:Text(sw?'Rejesha / Fungua':'Restore / Unlock')),
                            if(companies[i].code!='MN-HQ')...[
                              PopupMenuItem(value:'archive',child:Text(sw?'Hifadhi':'Archive')),
                              PopupMenuItem(value:'delete',child:Text(sw?'Futa':'Delete')),
                            ],
                          ]),
                      if (canEdit && companies[i].isActive) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: sw ? 'Hariri' : 'Edit',
                          icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
                          onPressed: () => _showEditBusinessUnitModal(companies[i]),
                        ),
                      ],
                    ],
                  ),
                ),
                if (i < companies.length - 1) const Divider(height: 1, color: AppColors.borderLight),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (selectedCompanyId != null && widget.state.businessUnits.isNotEmpty)
          _CleanCard(
            title: sw ? 'Maeneo & Idara' : 'Places & Teams',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: widget.state.businessUnits.any((b) => b.id == selectedCompanyId)
                      ? selectedCompanyId
                      : widget.state.businessUnits.first.id,
                  decoration: InputDecoration(labelText: s.selectCompanyView),
                  items: widget.state.businessUnits
                      .map((b) => DropdownMenuItem(value: b.id, child: Text('${b.code} — ${b.name}')))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _selectedOrgCompanyId = v);
                    _loadCompanyChildren(v);
                  },
                ),
                const SizedBox(height: 14),
                if (_loadingOrgChildren)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(sw ? 'Maeneo' : 'Places', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      if (canEdit)
                        TextButton.icon(
                          onPressed: () => _showAddLocationDialog(selectedCompanyId),
                          icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                          label: Text(sw ? 'Ongeza' : 'Add'),
                        ),
                    ],
                  ),
                  if (_locations.isEmpty)
                    Text(sw ? 'Hakuna maeneo' : 'No places yet', style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _locations
                          .map((l) => Chip(
                                avatar: const Icon(Icons.place_outlined, size: 15, color: AppColors.primaryBlue),
                                label: Text(l.name, style: const TextStyle(fontSize: 12)),
                              ))
                          .toList(),
                    ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.borderLight),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(sw ? 'Idara' : 'Teams', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      if (canEdit)
                        TextButton.icon(
                          onPressed: () => _showAddDepartmentDialog(selectedCompanyId),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text(sw ? 'Ongeza' : 'Add'),
                        ),
                    ],
                  ),
                  if (_departments.isEmpty)
                    Text(sw ? 'Hakuna idara' : 'No teams yet', style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _departments
                          .map((d) => Chip(label: Text(d.name, style: const TextStyle(fontSize: 12))))
                          .toList(),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  // ─── 4. SECURITY RULES ──────────────────────────────────────────────────────

  Widget _buildPoliciesSection() {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    return _CleanCard(
      title: s.settingsCardPolicies,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PolicySwitch(
            title: s.settingsPolicyDualPin,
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
            title: sw ? 'Weka PIN Mwanzoni' : 'First-Login PIN',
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
            title: sw ? 'Tahadhari ya Stoo' : 'Low Stock Alert',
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
            title: s.settingsPolicyBlindAudit,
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
            title: sw ? 'Zuia Deni Kubwa' : 'Credit Limit Hold',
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
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _policies.maxLoginAttempts.clamp(3, 10),
                  decoration: InputDecoration(labelText: sw ? 'Kikomo Kuingia' : 'Max Login Tries'),
                  items: [3, 4, 5, 6, 8, 10]
                      .map((v) => DropdownMenuItem(value: v, child: Text('$v')))
                      .toList(),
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
                  decoration: InputDecoration(labelText: sw ? 'Kikomo cha PIN' : 'Max PIN Tries'),
                  items: [2, 3, 4, 5, 6]
                      .map((v) => DropdownMenuItem(value: v, child: Text('$v')))
                      .toList(),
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
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _savePoliciesWithStepUp,
              icon: const Icon(Icons.verified_user_outlined, size: 16),
              label: Text(sw ? 'Hifadhi Sera' : 'Save Rules'),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 5. FINANCE ─────────────────────────────────────────────────────────────

  Widget _buildFinanceSection() {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Everyday Payment Accounts
        _CleanCard(
          title: sw ? 'Akaunti za Malipo' : 'Payment Info',
          child: ResponsiveGrid(
            desktopColumns: 2,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 12,
            runSpacing: 12,
            children: [
              TextField(
                controller: _bankNameCtrl,
                decoration: InputDecoration(labelText: sw ? 'Benki' : 'Bank Name'),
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
                controller: _lipaNambaCtrl,
                decoration: InputDecoration(labelText: sw ? 'Lipa Namba' : 'Lipa Namba'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Document Style (Icons first)
        _CleanCard(
          title: sw ? 'Muundo wa Bili' : 'Bill Style',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  _buildTemplateChoiceCard(
                    label: sw ? 'Kawaida' : 'Classic',
                    badge: sw ? 'Bora' : 'Standard',
                    icon: Icons.business_center_rounded,
                    isSelected: _invoiceTemplateStyle == 'corporate',
                    onTap: () => setState(() => _invoiceTemplateStyle = 'corporate'),
                  ),
                  _buildTemplateChoiceCard(
                    label: sw ? 'Rahisi' : 'Simple',
                    badge: sw ? 'Safi' : 'Clean',
                    icon: Icons.menu_book_rounded,
                    isSelected: _invoiceTemplateStyle == 'minimalist',
                    onTap: () => setState(() => _invoiceTemplateStyle = 'minimalist'),
                  ),
                  _buildTemplateChoiceCard(
                    label: sw ? 'Mzigo' : 'Delivery',
                    badge: sw ? 'Nyaraka' : 'Dispatch',
                    icon: Icons.local_shipping_rounded,
                    isSelected: _invoiceTemplateStyle == 'industrial',
                    onTap: () => setState(() => _invoiceTemplateStyle = 'industrial'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _invoiceFooterCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: sw ? 'Ujumbe wa Chini' : 'Footer Note',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Collapsed Technical Setup (VAT %, TRA EFD, SWIFT/BIC, Bank Branch, Terms, Sequences)
        _CleanCard(
          title: s.technicalSetup,
          trailing: Switch.adaptive(
            value: _showFinanceTechnical,
            onChanged: (v) => setState(() => _showFinanceTechnical = v),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_showFinanceTechnical) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _vatCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: sw ? 'Kodi VAT (%)' : 'VAT %'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _paymentTermsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: sw ? 'Siku za Malipo' : 'Payment Days'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: ['TZS', 'USD', 'KES', 'EUR'].contains(_financeCurrency) ? _financeCurrency : 'TZS',
                        decoration: InputDecoration(labelText: s.settingsLabelCurrency),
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
                const SizedBox(height: 10),
                _PolicySwitch(
                  title: 'TRA EFD',
                  value: _traEfdEnabled,
                  onChanged: (v) => setState(() => _traEfdEnabled = v),
                ),
                const SizedBox(height: 10),
                ResponsiveGrid(
                  desktopColumns: 2,
                  tabletColumns: 2,
                  mobileColumns: 1,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    TextField(
                      controller: _bankSwiftCtrl,
                      decoration: const InputDecoration(labelText: 'SWIFT/BIC'),
                    ),
                    TextField(
                      controller: _bankBranchCtrl,
                      decoration: InputDecoration(labelText: sw ? 'Tawi la Benki' : 'Bank Branch'),
                    ),
                    TextField(
                      controller: _quotationDaysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: sw ? 'Siku za Nukuu' : 'Quote Days'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _deliveryDisclaimerCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: sw ? 'Maelezo ya Mzigo' : 'Delivery Note',
                  ),
                ),
                if (_finance.codeSequences.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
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
                                Text(seq.nextPreview, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 14),
              ],
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _saveFinanceWithStepUp,
                  icon: const Icon(Icons.verified_user_outlined, size: 16),
                  label: Text(sw ? 'Hifadhi Fedha' : 'Save Finance'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTemplateChoiceCard({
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
        width: 170,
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
                Icon(icon, size: 22, color: isSelected ? AppColors.primaryBlue : AppColors.textMuted),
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
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? AppColors.primaryBlue : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 6. ALERTS ──────────────────────────────────────────────────────────────

  Widget _buildNotificationsSection() {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);

    return _CleanCard(
      title: sw ? 'Arifa' : 'Alerts',
      trailing: OutlinedButton.icon(
        onPressed: _isSendingTestAlert ? null : _sendTestAlert,
        icon: const Icon(Icons.send_outlined, size: 15),
        label: Text(_isSendingTestAlert ? '...' : (sw ? 'Jaribu' : 'Test Alert')),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PolicySwitch(
            title: sw ? 'Arifa Papo Hapo' : 'Live Alerts',
            value: _sseEnabled,
            onChanged: (v) => setState(() => _sseEnabled = v),
          ),
          _PolicySwitch(
            title: sw ? 'Arifa za Barua Pepe' : 'Email Alerts',
            value: _emailEnabled,
            onChanged: (v) => setState(() => _emailEnabled = v),
          ),
          _PolicySwitch(
            title: sw ? 'Arifa za Mfumo' : 'System Alerts',
            value: _webhookEnabled,
            onChanged: (v) => setState(() => _webhookEnabled = v),
          ),
          const SizedBox(height: 6),
          const Divider(height: 1, color: AppColors.borderLight),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              s.technicalSetup,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
            ),
            value: _showNotificationsTechnical,
            onChanged: (v) => setState(() => _showNotificationsTechnical = v),
          ),
          if (_showNotificationsTechnical) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _smtpHostCtrl,
                    decoration: const InputDecoration(labelText: 'SMTP Host'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _smtpFromCtrl,
                    decoration: InputDecoration(labelText: sw ? 'Barua ya Kutuma' : 'Sender Email'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _webhookUrlCtrl,
              decoration: InputDecoration(
                labelText: 'Webhook URL',
                hintText: _notifications.hasWebhookUrl ? '••••••••' : 'https://...',
              ),
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _isSavingNotifications ? null : _saveNotificationChannels,
              child: Text(_isSavingNotifications ? '...' : s.saveLabel),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 7. SYNC ────────────────────────────────────────────────────────────────

  Widget _buildServerSyncCard(bool sw) {
    final st = _serverSyncStatus;
    final enabled = st?['enabled'] == true;
    final status = st?['status']?.toString() ?? (st == null ? 'Unknown' : 'Disabled');
    final pending = (st?['pendingOutboxCount'] as num?)?.toInt() ?? 0;
    final applied = (st?['deliveredOrAppliedCount'] as num?)?.toInt() ?? 0;
    final failed = (st?['failedCount'] as num?)?.toInt() ?? 0;
    final dead = (st?['deadLetteredCount'] as num?)?.toInt() ?? 0;
    final conflicts = (st?['conflictCount'] as num?)?.toInt() ?? 0;
    final pendingAtt = (st?['pendingAttachmentsCount'] as num?)?.toInt() ?? 0;
    final lastSync = st?['lastSuccessfulSyncAtUtc']?.toString() ?? (sw ? 'Bado haijasawazishwa' : 'Never synced');
    final lastError = st?['lastError']?.toString();
    final nodes = (st?['nodes'] as List?)?.whereType<Map>().toList() ?? const [];
    final outboxFailures = (_serverSyncFailures?['outboxFailures'] as List?)?.whereType<Map>().toList() ?? const [];

    final tone = !enabled
        ? TrafficLightTone.amber
        : (failed > 0 || dead > 0 || status == 'Offline' || status == 'Degraded')
            ? TrafficLightTone.red
            : status == 'Healthy'
                ? TrafficLightTone.green
                : TrafficLightTone.amber;

    return _CleanCard(
      title: sw ? 'Usawazishaji wa Server ↔ Ofisi' : 'Server ↔ Office Sync',
      trailing: Wrap(
        spacing: 8,
        children: [
          if (failed > 0 || dead > 0)
            OutlinedButton.icon(
              onPressed: _isTriggeringServerSync ? null : _retryServerSyncFailures,
              icon: const Icon(Icons.replay_rounded, size: 15),
              label: Text(sw ? 'Jaribu Tena' : 'Retry Failed'),
            ),
          OutlinedButton.icon(
            onPressed: _isTriggeringServerSync ? null : _refreshServerSync,
            icon: const Icon(Icons.refresh_rounded, size: 15),
            label: Text(sw ? 'Onyesha Upya' : 'Refresh'),
          ),
          if (st?['nodeRole']?.toString() == 'OfficeNode' && enabled)
            OutlinedButton.icon(
              onPressed: _isTriggeringServerSync ? null : _triggerServerSyncNow,
              icon: const Icon(Icons.sync_rounded, size: 15),
              label: Text(sw ? 'Sync Sasa' : 'Sync Now'),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MagiqueStatusBadge.trafficLight(status: status, tone: tone),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${sw ? 'Mwisho' : 'Last sync'}: $lastSync',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildSyncStatPill(sw ? 'Zinasubiri' : 'Pending', '$pending', pending > 0 ? AppColors.warningAmber : AppColors.textSecondary),
              _buildSyncStatPill(sw ? 'Zimetumwa/Kutumika' : 'Delivered/Applied', '$applied', AppColors.successGreen),
              _buildSyncStatPill(sw ? 'Imeshindikana' : 'Failures', '${failed + dead}', (failed + dead) > 0 ? AppColors.dangerRed : AppColors.textSecondary),
              _buildSyncStatPill(sw ? 'Migongano' : 'Conflicts', '$conflicts', conflicts > 0 ? AppColors.warningAmber : AppColors.textSecondary),
              _buildSyncStatPill(sw ? 'Mafaili' : 'Attachments', '$pendingAtt', AppColors.primaryBlue),
            ],
          ),
          if (lastError != null && lastError.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(lastError, style: const TextStyle(fontSize: 12, color: AppColors.dangerRed, fontWeight: FontWeight.w600)),
          ],
          if (nodes.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.borderLight),
            const SizedBox(height: 8),
            Text(sw ? 'Server za Ofisi Zilizosajiliwa' : 'Registered Office Nodes',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            for (final n in nodes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${n['displayName'] ?? n['nodeId']} (${n['nodeId']})',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      'Push #${n['lastPushAckSeq'] ?? 0} · Pull #${n['lastPullAckSeq'] ?? 0}',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
          ],
          if (outboxFailures.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.borderLight),
            const SizedBox(height: 8),
            for (final f in outboxFailures.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  '${f['entityName']} (${f['operation']}): ${f['lastError'] ?? f['deliveryState']}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.dangerRed),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildSyncStatPill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$value ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildSystemHealthSection() {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final queue = OfflineSyncQueue();
    final pendingOps = queue.pendingOperations;
    final pendingCount = queue.pendingCount;
    final isSynced = pendingCount == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildServerSyncCard(sw),
        const SizedBox(height: 16),
        _CleanCard(
          title: sw ? 'Foleni ya Mtandao' : 'Offline Sync',
          trailing: OutlinedButton.icon(
            onPressed: _isSyncingOffline ? null : _syncOfflineQueueNow,
            icon: _isSyncingOffline
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync_rounded, size: 16),
            label: Text(_isSyncingOffline ? '...' : (sw ? 'Sawazisha' : 'Sync Now')),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    isSynced ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                    size: 20,
                    color: isSynced ? AppColors.successGreen : AppColors.warningAmber,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isSynced
                          ? (sw ? 'Zote zimesawazishwa' : 'Everything synced')
                          : (sw ? 'Zinasubiri $pendingCount' : '$pendingCount waiting'),
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(
                    status: isSynced ? (sw ? 'Imesawazishwa' : 'Synced') : '$pendingCount ${sw ? "inasubiri" : "pending"}',
                    tone: isSynced ? TrafficLightTone.green : TrafficLightTone.amber,
                  ),
                ],
              ),
              if (pendingOps.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppColors.borderLight),
                for (final op in pendingOps)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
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
        if (_capabilities.canManageSecurityPolicies) ...[
          const SizedBox(height: 16),
          _CleanCard(
            title: s.technicalSetup,
            trailing: Switch.adaptive(
              value: _showSystemTechnical,
              onChanged: (v) => setState(() => _showSystemTechnical = v),
            ),
            child: _showSystemTechnical
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildVersionRow(sw ? 'Toleo' : 'Version', AppVersion.version, isHighlight: true),
                      const Divider(height: 16, color: AppColors.borderLight),
                      _buildVersionRow(sw ? 'Namba' : 'Build', AppVersion.build.toString()),
                      const Divider(height: 16, color: AppColors.borderLight),
                      _buildVersionRow(sw ? 'Aina' : 'Edition', AppVersion.edition),
                      const Divider(height: 16, color: AppColors.borderLight),
                      _buildVersionRow('API', ApiService.baseUrl),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(Icons.check_circle_outline, size: 16, color: AppColors.successGreen),
                      const SizedBox(width: 8),
                      Text(
                        '${AppVersion.version} (${AppVersion.build})',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildVersionRow(String label, String value, {bool isHighlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 140,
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
  final Widget? trailing;
  final Widget child;

  const _CleanCard({
    required this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stackHeader = trailing != null && constraints.maxWidth < 460;
              final titleText = Text(
                title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              );

              if (stackHeader) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleText,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerLeft, child: trailing!),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: titleText),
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
    ),
    );
  }
}

class _PolicySwitch extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PolicySwitch({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
          const SizedBox(width: 12),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
