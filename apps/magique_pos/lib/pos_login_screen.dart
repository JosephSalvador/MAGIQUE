import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_ui/magique_ui.dart';
import 'pos_brand_theme.dart';

/// Hospitality & Bar POS Sign-In & Shared Terminal Lock Screen.
/// - Unprovisioned terminal: Manager email/password setup (with Terminal PIN fallback).
/// - Provisioned shared terminal: Night-Bar Split-Screen Staff Grid + Auto-Submit 4-Digit Numpad.
class PosLoginScreen extends StatefulWidget {
  final AppState state;

  const PosLoginScreen({super.key, required this.state});

  @override
  State<PosLoginScreen> createState() => _PosLoginScreenState();
}

class _PosLoginScreenState extends State<PosLoginScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _gatewayCodeCtrl = TextEditingController();
  final TextEditingController _gatewayPinCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _showManagementGateway = false;
  int _gatewayTab = 0; // 0 = Portal Email & Password, 1 = Staff Code & PIN

  EmployeeAccount? _selectedStaff;
  String _pin = '';
  String? _pinError;
  bool _awaitingRolePick = false;
  bool _showMostlyUsedOnly = false;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _gatewayCodeCtrl.dispose();
    _gatewayPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _openTerminalPinFallback() async {
    await WorkstationTerminalDialog.show(
      context: context,
      state: widget.state,
      terminalCode: widget.state.posTerminalCode,
    );
  }

  Future<void> _forceUpdateWithoutLogin() async {
    final sw = widget.state.isSwahili;
    final status = await platformForceUpdateDesktopPos();
    if (!mounted) return;
    if (status == 'LAUNCHED') {
      AppToast.success(
        context,
        sw ? 'Inaanzisha sasisho la POS... Programu itafunguka upya.' : 'Updating POS... App will restart automatically.',
      );
      return;
    }
    if (status == 'RESET_ONLY') {
      AppToast.info(
        context,
        sw ? 'Funga na ufungue tena Magique Bar POS kupata sasisho.' : 'Close and reopen Magique Bar POS to install the update.',
      );
      return;
    }
    final url = '${ApiService.baseUrl}/api/v1/downloads/apk/magique-pos';
    final androidRes = await platformDownloadAndInstallApk(url, fileName: 'magique-pos-latest.apk');
    if (!mounted) return;
    if (androidRes == 'INSTALLER_LAUNCHED') {
      AppToast.success(context, sw ? 'Sasisho limepakuliwa — thibitisha usakinishaji' : 'Update downloaded — confirm install');
    } else {
      AppToast.info(context, sw ? 'Sasisho linapatikana kwenye toleo jipya la POS' : 'Check latest POS update on your device');
    }
  }

  Future<void> _handlePasswordLogin() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final sw = widget.state.isSwahili;

    if (email.isEmpty || password.isEmpty) {
      AppToast.warning(
        context,
        sw ? 'Weka barua pepe na nywila' : 'Enter email & password',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await ApiService.login(email: email, password: password);
      if (!mounted) return;
      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        if (user != null) {
          final alreadyProvisioned = widget.state.posTerminalProvisioned;
          final existingBuId = widget.state.posBusinessUnitId;
          final userBuId = user['businessUnitId']?.toString();
          final targetBuId = (alreadyProvisioned && existingBuId != null && existingBuId.isNotEmpty)
              ? existingBuId
              : userBuId;
          String? terminalCode = alreadyProvisioned ? widget.state.posTerminalCode : null;
          if (!alreadyProvisioned && targetBuId != null && targetBuId.isNotEmpty) {
            final reg = await ApiService.registerPosTerminal(businessUnitId: targetBuId);
            if (reg['success'] == true && reg['data'] is Map<String, dynamic>) {
              terminalCode = reg['data']['terminalCode']?.toString();
            }
          }
          if (!mounted) return;
          widget.state.loginWithUserData(user);
          if (!alreadyProvisioned && targetBuId != null &&
              targetBuId.isNotEmpty && terminalCode != null && terminalCode.isNotEmpty) {
            await widget.state.provisionPosTerminal(
              terminalCode: terminalCode,
              businessUnitId: targetBuId,
            );
          }
        }
      } else {
        AppToast.error(
          context,
          res['error']?.toString() ?? (sw ? 'Imeshindwa kuingia' : 'Sign-in failed'),
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(
          context,
          sw ? 'Tatizo la mtandao' : 'Network error',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGatewayPinLogin() async {
    final codeOrEmail = _gatewayCodeCtrl.text.trim();
    final pin = _gatewayPinCtrl.text.trim();
    final sw = widget.state.isSwahili;

    if (codeOrEmail.isEmpty || pin.length != 4) {
      AppToast.warning(
        context,
        sw ? 'Weka namba/barua pepe na PIN ya tarakimu 4' : 'Enter staff code or email and 4-digit PIN',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await ApiService.terminalPinLogin(
        employeeCodeOrEmail: codeOrEmail,
        pin: pin,
        terminalCode: widget.state.posTerminalCode,
        terminalBusinessUnitId: widget.state.posBusinessUnitId,
        applySession: false,
      );
      if (!mounted) return;
      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        if (user != null) {
          final roles = <String>{if ((user['roleName'] ?? user['roleTitle']) is String) (user['roleName'] ?? user['roleTitle']) as String,
            ...((user['secondaryRoles'] as List?) ?? const []).whereType<String>()}
            .where(_isPosRole).toList();
          String? selected;
          if (roles.length > 1) {
            selected = await showDialog<String>(context: context, builder: (dialog) => SimpleDialog(
              title: Text(sw ? 'Chagua jukumu la POS' : 'Choose POS role'),
              children: [for (final role in roles) SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, role), child: Text(role))]));
            if (selected == null || !mounted) return;
          } else if (roles.length == 1) {
            selected = roles.first;
          }
          if (selected == null) {
            AppToast.error(context, sw ? 'Hakuna jukumu la POS lililoidhinishwa.' : 'No assigned POS role.');
            return;
          }
          final authenticated = await ApiService.terminalPinLogin(employeeCodeOrEmail: codeOrEmail,
            pin: pin, terminalCode: widget.state.posTerminalCode,
            terminalBusinessUnitId: widget.state.posBusinessUnitId, selectedRole: selected);
          if (!mounted || authenticated['success'] != true) return;
          final sessionUser = (authenticated['data'] as Map)['user'] as Map<String, dynamic>;
          _gatewayPinCtrl.clear();
          widget.state.loginWithUserData(sessionUser);
        }
      } else {
        if (res['offlineEligible'] == true) {
          final identity = codeOrEmail.toLowerCase();
          final matches = widget.state.employees.where((e) =>
            e.code.toLowerCase() == identity || e.email?.toLowerCase() == identity);
          if (matches.isNotEmpty) {
            try {
              final offline = await BarOfflineTill.instance.offlineLogin(matches.first.id, pin);
              if (offline != null && mounted) {
                _gatewayPinCtrl.clear();
                widget.state.loginWithUserData(offline);
                return;
              }
            } catch (_) {}
          }
        }
        if (!mounted) return;
        AppToast.error(
          context,
          res['error']?.toString() ?? (sw ? 'PIN au kitambulisho si sahihi' : 'Invalid code or PIN'),
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(context, sw ? 'Tatizo la mtandao' : 'Network error');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _selectStaff(EmployeeAccount emp, {required bool isWide}) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedStaff = emp;
      _pin = '';
      _pinError = null;
      _awaitingRolePick = false;
    });
    if (!isWide) {
      _showMobilePinSheet(emp);
    }
  }

  void _onPinDigit(String digit, {VoidCallback? onCloseSheet}) {
    if (_isLoading || _selectedStaff == null || _pin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += digit;
      _pinError = null;
    });
    if (_pin.length == 4) {
      final roles = _posRoles(_selectedStaff!);
      if (roles.length >= 2) {
        setState(() => _awaitingRolePick = true);
      } else {
        _submitStaffPin(selectedRole: roles.firstOrNull, onCloseSheet: onCloseSheet);
      }
    }
  }

  void _onPinBackspace() {
    if (_isLoading || _pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _pinError = null;
      _awaitingRolePick = false;
    });
  }

  void _onPinClear() {
    if (_isLoading) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin = '';
      _pinError = null;
      _awaitingRolePick = false;
    });
  }

  Future<void> _submitStaffPin({String? selectedRole, VoidCallback? onCloseSheet}) async {
    final staff = _selectedStaff;
    if (staff == null || _pin.length != 4) return;
    final sw = widget.state.isSwahili;

    setState(() {
      _isLoading = true;
      _pinError = null;
      _awaitingRolePick = false;
    });

    try {
      final cleanSelectedRole = selectedRole
          ?.replaceAll(' ', '')
          .replaceAll('/', '')
          .replaceAll('-', '')
          .trim();

      // A valid downloaded grant verifies the PIN locally; reconnect behind
      // the login screen rather than waiting twenty seconds for a timeout.
      if (!kIsWeb) {
        try {
          final cached = await BarOfflineTill.instance.offlineLogin(staff.id, _pin, selectedRole: cleanSelectedRole);
          if (cached != null && mounted) {
            await widget.state.recordPosStaffUsage(staff.id);
            onCloseSheet?.call();
            widget.state.loginWithUserData(cached);
            return;
          }
        } catch (_) { /* Online login can recover a changed PIN or expired grant. */ }
      }
      final res = await ApiService.terminalPinLogin(
        employeeCodeOrEmail: staff.code.isNotEmpty ? staff.code : (staff.email ?? ''),
        pin: _pin,
        terminalCode: widget.state.posTerminalCode,
        selectedRole: cleanSelectedRole,
        terminalBusinessUnitId: widget.state.posBusinessUnitId,
      );

      if (!mounted) return;
      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        await widget.state.recordPosStaffUsage(staff.id);
        onCloseSheet?.call();
        if (user != null) {
          try { await BarOfflineTill.instance.cacheLoginProfile(staff.id, user); } catch (_) {}
          if (!mounted) return;
          // Immediately apply the latest DB role, secondary roles & permissions returned by terminalPinLogin
          widget.state.loginWithUserData(user);
        }
        return;
      }

      if (res['offlineEligible'] == true) {
        try {
          final offline = await BarOfflineTill.instance.offlineLogin(staff.id, _pin);
          if (offline != null && mounted) {
            onCloseSheet?.call();
            widget.state.loginWithUserData(offline);
            return;
          }
        } on StateError catch (e) {
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _pin = '';
            _pinError = e.message == 'Incorrect PIN.'
                ? (sw ? 'PIN si sahihi' : 'Incorrect PIN')
                : (sw ? 'Ruhusa ya offline imeisha au PIN imefungwa. Unganisha mtandao.'
                      : 'Offline access expired or PIN locked. Connect to refresh.');
          });
          return;
        } catch (_) { /* Offline authorization unavailable. */ }
      }

      if (AppState.enableDemoMode && !ApiService.hasActiveSession) {
        await widget.state.recordPosStaffUsage(staff.id);
        onCloseSheet?.call();
        widget.state.switchPersonaByName(selectedRole ?? staff.roleTitle);
        widget.state.login();
        return;
      }

      setState(() {
        _isLoading = false;
        _pin = '';
        _pinError = res['error']?.toString() ?? (sw ? 'PIN si sahihi' : 'Invalid PIN');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _pin = '';
        _pinError = sw ? 'Tatizo la mtandao' : 'Network error';
      });
    }
  }

  Future<void> _showMobilePinSheet(EmployeeAccount emp) async {
    final isDark = widget.state.isPosDarkMode;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PosBrandTheme.surface(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: PosBrandTheme.border(isDark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildNumpadPanel(
                      isDark: isDark,
                      onSelectRole: (r) => _submitStaffPin(
                        selectedRole: r,
                        onCloseSheet: () {
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                      ),
                      onDigit: (d) {
                        _onPinDigit(
                          d,
                          onCloseSheet: () {
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                        );
                        setSheetState(() {});
                      },
                      onClear: () {
                        _onPinClear();
                        setSheetState(() {});
                      },
                      onBackspace: () {
                        _onPinBackspace();
                        setSheetState(() {});
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _roleFilter = 'all'; // 'all' | 'waiter' | 'bartender' | 'kitchen'

  static bool _isFrontlinePosRole(String rawRole) {
    final norm = rawRole.toLowerCase().replaceAll(RegExp(r'[\s_\-/]'), '');
    return norm.contains('waiter') ||
        norm.contains('bartender') ||
        norm.contains('kitchen') ||
        norm.contains('chef');
  }

  bool _isBarEligible(EmployeeAccount emp) {
    // The shared terminal grid is for waiters, bartenders, and kitchen staff.
    // Frontline staff can remain selectable when they also have cashier access.
    if (emp.status.toLowerCase() != 'active') return false;
    final roles = emp.allRoles.isNotEmpty ? emp.allRoles : [emp.roleTitle];
    if (!roles.any(_isFrontlinePosRole)) return false;

    // Strictly lock to this terminal's venue when provisioned
    final buId = widget.state.posBusinessUnitId;
    if (buId != null &&
        buId.isNotEmpty &&
        emp.businessUnitId != null &&
        emp.businessUnitId!.isNotEmpty) {
      return emp.businessUnitId == buId;
    }
    return true;
  }

  List<String> _posRoles(EmployeeAccount emp) {
    final roles = emp.allRoles.isNotEmpty ? emp.allRoles : [emp.roleTitle];
    return roles.where(_isPosRole).toList();
  }

  static bool _isPosRole(String r) {
      final n = r.toLowerCase().replaceAll(RegExp(r'[\s_\-/]'), '');
      return _isFrontlinePosRole(r) || n == 'cashier' || n == 'keshia' || n.contains('barcashier') ||
        n.contains('mainstoremanager') || n.contains('baroperationsmanager') ||
        n.contains('barsupervisor') || n.contains('groupbarmanager') ||
        n.contains('managingdirector') || n.contains('directorofoperations') ||
        n.contains('executiveowner');
  }

  bool _matchesRoleFilter(EmployeeAccount emp) {
    if (_roleFilter == 'all') return true;
    final role = emp.roleTitle.toLowerCase().replaceAll(' ', '');
    switch (_roleFilter) {
      case 'waiter':
        return role.contains('waiter');
      case 'bartender':
        return role.contains('bartender');
      case 'kitchen':
        return role.contains('kitchen') || role.contains('chef');
      default:
        return true;
    }
  }

  int _barPriority(EmployeeAccount emp) {
    final role = emp.roleTitle.toLowerCase();
    if (role.contains('waiter') ||
        role.contains('bartender') ||
        role.contains('kitchen') ||
        role.contains('chef')) {
      return 2;
    }
    return 0;
  }

  List<EmployeeAccount> _filteredStaff() {
    final usage = widget.state.posStaffUsageCounts;
    final eligible = widget.state.employees
        .where((e) => _isBarEligible(e) && _matchesRoleFilter(e))
        .toList();

    eligible.sort((a, b) {
      final ua = usage[a.id] ?? 0;
      final ub = usage[b.id] ?? 0;
      if (ua != ub) return ub.compareTo(ua);
      final pa = _barPriority(a);
      final pb = _barPriority(b);
      if (pa != pb) return pb.compareTo(pa);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    if (_showMostlyUsedOnly) {
      final used = eligible.where((e) => (usage[e.id] ?? 0) > 0).toList();
      if (used.isNotEmpty) return used;
      return eligible.where((e) => _barPriority(e) > 0).toList();
    }
    return eligible;
  }

  String _formattedClock() {
    final h = _now.hour.toString().padLeft(2, '0');
    final m = _now.minute.toString().padLeft(2, '0');
    final s = _now.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final isDark = widget.state.isPosDarkMode;
    final isProvisioned = widget.state.posTerminalProvisioned &&
        widget.state.posBusinessUnitId?.trim().isNotEmpty == true;
    final isWide = MediaQuery.sizeOf(context).width >= 720;

    if (!isProvisioned && !_showManagementGateway) {
      return _buildUnconfiguredStaffScreen(isDark, sw);
    }
    if (!isProvisioned || _showManagementGateway) {
      return _buildProvisionOrPasswordView(context, isDark, s, sw, isProvisioned);
    }

    return Scaffold(
      backgroundColor: PosBrandTheme.canvas(isDark),
      body: SafeArea(
        child: Column(
          children: [
            AppUpdateBanner(appId: 'magique-pos', isSwahili: sw, darkMode: isDark),
            _buildTerminalHeader(isDark, sw),
            Expanded(
              child: isWide
                  ? Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: _buildStaffGridPane(isDark, sw, isWide: true),
                        ),
                        VerticalDivider(width: 1, color: PosBrandTheme.border(isDark)),
                        Expanded(
                          flex: 4,
                          child: Container(
                            color: PosBrandTheme.surface(isDark),
                            padding: const EdgeInsets.all(20),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 360),
                                child: _buildNumpadPanel(
                                  isDark: isDark,
                                  onSelectRole: (r) => _submitStaffPin(selectedRole: r),
                                  onDigit: (d) => _onPinDigit(d),
                                  onClear: _onPinClear,
                                  onBackspace: _onPinBackspace,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : _buildStaffGridPane(isDark, sw, isWide: false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnconfiguredStaffScreen(bool isDark, bool sw) {
    return Scaffold(
      backgroundColor: PosBrandTheme.canvas(isDark),
      body: SafeArea(
        child: Column(
          children: [
            AppUpdateBanner(appId: 'magique-pos', isSwahili: sw, darkMode: isDark),
            _buildTerminalHeader(isDark, sw),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.groups_rounded, size: 48, color: PosBrandTheme.accent(isDark)),
                        const SizedBox(height: 16),
                        Text(sw ? 'Kuingia kwa Wafanyakazi' : 'Staff Login',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: PosBrandTheme.ink(isDark))),
                        const SizedBox(height: 8),
                        Text(sw
                          ? 'Unganisha terminal na venue kwanza ili majina ya wafanyakazi yaonekane hapa.'
                          : 'Set up this terminal for its venue to load the staff list.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: PosBrandTheme.muted(isDark))),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () => setState(() => _showManagementGateway = true),
                          icon: const Icon(Icons.settings_rounded),
                          label: Text(sw ? 'Sanidi Terminal' : 'Set Up Terminal'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTerminalHeader(bool isDark, bool sw) {
    return LayoutBuilder(builder: (context, constraints) =>
      _buildTerminalHeaderContent(isDark, sw, constraints.maxWidth < 560));
  }

  Widget _buildTerminalHeaderContent(bool isDark, bool sw, bool isCompact) {
    final accent = PosBrandTheme.accent(isDark);
    if (isCompact) {
      return Container(
        color: PosBrandTheme.surface(isDark),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Magique POS • ${widget.state.posTerminalCode}',
              style: TextStyle(fontWeight: FontWeight.w800, color: PosBrandTheme.ink(isDark))),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => setState(() { _showManagementGateway = true; _gatewayTab = 0; }),
                  icon: const Icon(Icons.admin_panel_settings_rounded, size: 18),
                  label: const Text('Portal'),
                ),
                IconButton(tooltip: sw ? 'Sasisha POS Sasa' : 'Force Update POS',
                  onPressed: _forceUpdateWithoutLogin, icon: const Icon(Icons.system_update_alt_rounded)),
                IconButton(tooltip: isDark ? (sw ? 'Mwanga' : 'Light Mode') : (sw ? 'Usiku' : 'Dark Mode'),
                  onPressed: widget.state.togglePosDarkMode,
                  icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: accent)),
                for (final language in AppLanguage.values)
                  TextButton(onPressed: () => widget.state.setLanguage(language),
                    child: Text(language == AppLanguage.swahili ? 'SW' : 'EN')),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: PosBrandTheme.surface(isDark),
        border: Border(bottom: BorderSide(color: PosBrandTheme.border(isDark))),
      ),
      child: Row(
        children: [
          MagiqueLogoBadge(size: 32, showText: false, isDark: isDark),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  String.fromEnvironment('OFFICE_SERVER_URL') != '' ? 'Magique POS Office 2.1.0' : 'Magique POS',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: PosBrandTheme.ink(isDark),
                  ),
                ),
                Text(
                  '${widget.state.posTerminalCode} • ${_formattedClock()}',
                  style: TextStyle(fontSize: 11.5, color: PosBrandTheme.muted(isDark), fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _showManagementGateway = true;
              _gatewayTab = 0;
            }),
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              side: BorderSide(color: accent.withValues(alpha: 0.55)),
              backgroundColor: accent.withValues(alpha: isDark ? 0.14 : 0.08),
              padding: EdgeInsets.symmetric(horizontal: isCompact ? 10 : 12, vertical: 8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.admin_panel_settings_rounded, size: 17),
            label: Text(
              isCompact
                  ? (sw ? 'Portal' : 'Portal')
                  : (sw ? 'Lango la Meneja / Portal' : 'Manager / Portal'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: sw ? 'Sasisha POS Sasa' : 'Force Update POS',
            icon: Icon(
              Icons.system_update_alt_rounded,
              color: accent,
              size: 20,
            ),
            onPressed: _forceUpdateWithoutLogin,
          ),
          IconButton(
            tooltip: isDark ? (sw ? 'Mwanga' : 'Light Mode') : (sw ? 'Usiku' : 'Dark Mode'),
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: accent,
              size: 20,
            ),
            onPressed: widget.state.togglePosDarkMode,
          ),
          const SizedBox(width: 4),
          SegmentedButton<AppLanguage>(
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 10)),
              textStyle: WidgetStateProperty.all(
                const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
            segments: const [
              ButtonSegment(value: AppLanguage.english, label: Text('EN')),
              ButtonSegment(value: AppLanguage.swahili, label: Text('SW')),
            ],
            selected: {widget.state.currentLanguage},
            onSelectionChanged: (sel) => widget.state.setLanguage(sel.first),
          ),
        ],
      ),
    );
  }

  Widget _buildStaffGridPane(bool isDark, bool sw, {required bool isWide}) {
    final staffList = _filteredStaff();
    final accent = PosBrandTheme.accent(isDark);
    final accentSoft = PosBrandTheme.accentSoft(isDark);
    final usage = widget.state.posStaffUsageCounts;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in [
                ('all', sw ? 'Wote' : 'All'),
                ('waiter', sw ? 'Wahudumu' : 'Waiters'),
                ('bartender', sw ? 'Bartender' : 'Bartenders'),
                ('kitchen', sw ? 'Jikoni' : 'Kitchen'),
              ])
                ChoiceChip(
                  selected: !_showMostlyUsedOnly && _roleFilter == f.$1,
                  onSelected: (_) => setState(() {
                    _showMostlyUsedOnly = false;
                    _roleFilter = f.$1;
                  }),
                  label: Text(
                    f.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: (!_showMostlyUsedOnly && _roleFilter == f.$1)
                          ? PosBrandTheme.onAccent(isDark)
                          : PosBrandTheme.ink(isDark),
                    ),
                  ),
                  selectedColor: accent,
                  backgroundColor: PosBrandTheme.surface(isDark),
                  side: BorderSide(color: PosBrandTheme.border(isDark)),
                ),
              ChoiceChip(
                selected: _showMostlyUsedOnly,
                onSelected: (_) => setState(() {
                  _showMostlyUsedOnly = true;
                  _roleFilter = 'all';
                }),
                avatar: Icon(
                  Icons.star_rounded,
                  size: 16,
                  color: _showMostlyUsedOnly ? PosBrandTheme.onAccent(isDark) : accentSoft,
                ),
                label: Text(
                  sw ? 'Wanaotumia Zaidi' : 'Most Used',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _showMostlyUsedOnly
                        ? PosBrandTheme.onAccent(isDark)
                        : PosBrandTheme.ink(isDark),
                  ),
                ),
                selectedColor: accent,
                backgroundColor: PosBrandTheme.surface(isDark),
                side: BorderSide(color: PosBrandTheme.border(isDark)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: staffList.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna wahudumu waliosajiliwa' : 'No service staff found',
                      style: TextStyle(color: PosBrandTheme.muted(isDark)),
                    ),
                  )
                : GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: isWide ? 4 : 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      mainAxisExtent: 108,
                    ),
                    itemCount: staffList.length,
                    itemBuilder: (ctx, idx) {
                      final emp = staffList[idx];
                      final isSelected = _selectedStaff?.id == emp.id;
                      final isFrequent = (usage[emp.id] ?? 0) > 0;
                      final initials = emp.name
                          .trim()
                          .split(RegExp(r'\s+'))
                          .where((p) => p.isNotEmpty)
                          .take(2)
                          .map((p) => p[0].toUpperCase())
                          .join();

                      return Material(
                        color: isSelected
                            ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
                            : PosBrandTheme.surface(isDark),
                        borderRadius: AppRadius.radiusMd,
                        child: InkWell(
                          borderRadius: AppRadius.radiusMd,
                          onTap: () => _selectStaff(emp, isWide: isWide),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.radiusMd,
                              border: Border.all(
                                color: isSelected ? accent : PosBrandTheme.border(isDark),
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Stack(
                              children: [
                                if (isFrequent)
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Icon(Icons.star_rounded, size: 14, color: accentSoft),
                                  ),
                                Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: accentSoft.withValues(alpha: 0.18),
                                        child: Text(
                                          initials.isEmpty ? 'U' : initials,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        emp.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: PosBrandTheme.ink(isDark),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _friendlyRoleLabel(String rawRole, bool sw) {
    final norm = rawRole.toLowerCase().replaceAll(' ', '');
    if (norm.contains('waiter')) return sw ? 'Muhudumu' : 'Waiter';
    if (norm.contains('bartender')) return sw ? 'Mhudumu wa Baa' : 'Bartender';
    if (norm.contains('cashier')) return sw ? 'Keshia' : 'Cashier';
    if (norm.contains('kitchen') || norm.contains('chef')) return sw ? 'Mpishi / Jikoni' : 'Cooker / Jikoni';
    if (norm.contains('supervisor')) return sw ? 'Msimamizi' : 'Bar Supervisor';
    if (norm.contains('baroperations') || norm.contains('barmanager')) return sw ? 'Meneja Baa' : 'Bar Manager';
    if (norm.contains('director')) return sw ? 'Mkurugenzi' : 'Managing Director';
    return rawRole;
  }

  Widget _buildNumpadPanel({
    required bool isDark,
    required void Function(String role) onSelectRole,
    required void Function(String digit) onDigit,
    required VoidCallback onClear,
    required VoidCallback onBackspace,
  }) {
    final sw = widget.state.isSwahili;
    final staff = _selectedStaff;
    final accent = PosBrandTheme.accent(isDark);

    if (_awaitingRolePick && staff != null && _posRoles(staff).length >= 2) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PosBrandTheme.canvas(isDark),
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: accent),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  staff.name,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: PosBrandTheme.ink(isDark)),
                ),
                const SizedBox(height: 2),
                Text(
                  sw ? 'Leo unafanya kazi kama:' : 'Working today as:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: accent),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final role in _posRoles(staff))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : () => onSelectRole(role),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: PosBrandTheme.onAccent(isDark),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.badge_outlined, size: 20),
                  label: Text(
                    _friendlyRoleLabel(role, sw),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          TextButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.arrow_back_rounded, size: 16),
            label: Text(sw ? 'Rudi / Weka PIN Upya' : 'Back / Re-enter PIN'),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: PosBrandTheme.canvas(isDark),
            borderRadius: AppRadius.radiusMd,
            border: Border.all(color: PosBrandTheme.border(isDark)),
          ),
          child: Row(
            children: [
              Icon(
                staff != null ? Icons.person_rounded : Icons.touch_app_rounded,
                color: staff != null ? accent : PosBrandTheme.muted(isDark),
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      staff != null
                          ? staff.name
                          : (sw ? 'Gusa jina lako kushoto' : 'Tap your name on the left'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: staff != null ? PosBrandTheme.ink(isDark) : PosBrandTheme.muted(isDark),
                      ),
                    ),
                    if (staff != null)
                      Text(
                        sw ? 'Weka PIN ya tarakimu 4' : 'Enter 4-digit PIN (auto-login)',
                        style: TextStyle(fontSize: 11, color: PosBrandTheme.muted(isDark)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) {
            final filled = i < _pin.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? accent : Colors.transparent,
                border: Border.all(
                  color: filled ? accent : PosBrandTheme.border(isDark),
                  width: 2,
                ),
              ),
            );
          }),
        ),
        if (_pinError != null) ...[
          const SizedBox(height: 12),
          Text(
            _pinError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
        if (_isLoading) ...[
          const SizedBox(height: 12),
          Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            ),
          ),
        ],
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            for (final d in ['7', '8', '9', '4', '5', '6', '1', '2', '3'])
              _PosKeypadBtn(
                label: d,
                isDark: isDark,
                enabled: staff != null && !_isLoading,
                onTap: () => onDigit(d),
              ),
            _PosKeypadBtn(
              label: 'CLR',
              isDark: isDark,
              textColor: Colors.redAccent,
              enabled: staff != null && !_isLoading,
              onTap: onClear,
            ),
            _PosKeypadBtn(
              label: '0',
              isDark: isDark,
              enabled: staff != null && !_isLoading,
              onTap: () => onDigit('0'),
            ),
            _PosKeypadBtn(
              icon: Icons.backspace_outlined,
              isDark: isDark,
              enabled: staff != null && !_isLoading,
              onTap: onBackspace,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runAlignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: _openTerminalPinFallback,
              icon: Icon(Icons.dialpad_rounded, size: 16, color: PosBrandTheme.muted(isDark)),
              label: Text(
                sw ? 'Namba ya Mhudumu' : 'Staff Code',
                style: TextStyle(fontSize: 12, color: PosBrandTheme.muted(isDark)),
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() {
                _showManagementGateway = true;
                _gatewayTab = 0;
              }),
              icon: Icon(Icons.admin_panel_settings_rounded, size: 16, color: accent),
              label: Text(
                sw ? 'Lango la Meneja' : 'Portal / Manager',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProvisionOrPasswordView(
    BuildContext context,
    bool isDark,
    AppStrings s,
    bool sw,
    bool isProvisioned,
  ) {
    final accent = PosBrandTheme.accent(isDark);
    final surface = PosBrandTheme.surface(isDark);
    final canvas = PosBrandTheme.canvas(isDark);
    final border = PosBrandTheme.border(isDark);
    final ink = PosBrandTheme.ink(isDark);
    final muted = PosBrandTheme.muted(isDark);

    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Column(
          children: [
            AppUpdateBanner(appId: 'magique-pos', isSwahili: sw, darkMode: isDark),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: AppRadius.radiusXl,
                        border: Border.all(color: border),
                        boxShadow: isDark ? null : AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: MagiqueLogoBadge(size: 36, showText: true, isDark: isDark),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: sw ? 'Sasisha POS Sasa' : 'Force Update POS',
                                    icon: Icon(
                                      Icons.system_update_alt_rounded,
                                      color: accent,
                                      size: 20,
                                    ),
                                    onPressed: _forceUpdateWithoutLogin,
                                  ),
                                  IconButton(
                                    tooltip: isDark ? (sw ? 'Mwanga' : 'Light Mode') : (sw ? 'Usiku' : 'Dark Mode'),
                                    icon: Icon(
                                      isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                                      color: accent,
                                      size: 20,
                                    ),
                                    onPressed: widget.state.togglePosDarkMode,
                                  ),
                                  SegmentedButton<AppLanguage>(
                                    showSelectedIcon: false,
                                    style: ButtonStyle(
                                      visualDensity: VisualDensity.compact,
                                      textStyle: WidgetStateProperty.all(
                                        const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    segments: const [
                                      ButtonSegment(value: AppLanguage.english, label: Text('EN')),
                                      ButtonSegment(value: AppLanguage.swahili, label: Text('SW')),
                                    ],
                                    selected: {widget.state.currentLanguage},
                                    onSelectionChanged: (sel) => widget.state.setLanguage(sel.first),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  isProvisioned ? Icons.admin_panel_settings_rounded : Icons.local_bar_rounded,
                                  size: 22,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isProvisioned
                                          ? (sw ? 'Lango la Meneja / Portal' : 'Manager / Portal Gateway')
                                          : (sw ? 'Baa ya Magique' : 'Magique Bar'),
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: ink,
                                      ),
                                    ),
                                    Text(
                                      isProvisioned
                                          ? (sw
                                              ? 'Kuingia tofauti kwa Mameneja, Makashia & Watumiaji wa Portal'
                                              : 'Separate sign-in for managers, cashiers & portal staff')
                                          : (sw ? 'Washa Kituo cha POS' : 'Provision Terminal'),
                                      style: TextStyle(fontSize: 12, color: muted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          if (isProvisioned) ...[
                            SegmentedButton<int>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                  value: 0,
                                  icon: const Icon(Icons.mail_outline_rounded, size: 16),
                                  label: Text(sw ? 'Akaunti ya Portal' : 'Portal Email'),
                                ),
                                ButtonSegment(
                                  value: 1,
                                  icon: const Icon(Icons.dialpad_rounded, size: 16),
                                  label: Text(sw ? 'Namba + PIN' : 'Code + PIN'),
                                ),
                              ],
                              selected: {_gatewayTab},
                              onSelectionChanged: (sel) => setState(() => _gatewayTab = sel.first),
                            ),
                            const SizedBox(height: 16),
                          ] else ...[
                            SizedBox(
                              height: 52,
                              child: ElevatedButton.icon(
                                onPressed: _isLoading ? null : _openTerminalPinFallback,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: PosBrandTheme.onAccent(isDark),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                icon: const Icon(Icons.dialpad_rounded, size: 22),
                                label: Text(
                                  s.loginTerminalBtn,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (isProvisioned && _gatewayTab == 1) ...[
                            TextField(
                              controller: _gatewayCodeCtrl,
                              style: TextStyle(color: ink),
                              decoration: InputDecoration(
                                labelText: sw ? 'Namba ya Mhudumu au Barua Pepe' : 'Staff Code or Email',
                                labelStyle: TextStyle(color: muted),
                                hintText: sw ? 'mf. EMP-001 au manager@magique.co.tz' : 'e.g. EMP-001 or manager@magique.co.tz',
                                hintStyle: TextStyle(color: muted.withValues(alpha: 0.6)),
                                prefixIcon: Icon(Icons.badge_outlined, size: 18, color: muted),
                                filled: true,
                                fillColor: canvas,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: border),
                                ),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _gatewayPinCtrl,
                              obscureText: true,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                              onSubmitted: (_) => _handleGatewayPinLogin(),
                              style: TextStyle(color: ink, letterSpacing: 6, fontWeight: FontWeight.w800),
                              decoration: InputDecoration(
                                labelText: sw ? 'PIN ya Tarakimu 4' : '4-Digit Security PIN',
                                labelStyle: TextStyle(color: muted, letterSpacing: 0),
                                hintText: '••••',
                                hintStyle: TextStyle(color: muted.withValues(alpha: 0.6)),
                                prefixIcon: Icon(Icons.pin_outlined, size: 18, color: muted),
                                filled: true,
                                fillColor: canvas,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: border),
                                ),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: _isLoading ? null : _handleGatewayPinLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: PosBrandTheme.onAccent(isDark),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: _isLoading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.login_rounded, size: 18),
                                label: Text(
                                  sw ? 'Ingia POS kwa PIN' : 'Enter POS with PIN',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ] else ...[
                            TextField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              style: TextStyle(color: ink),
                              decoration: InputDecoration(
                                labelText: s.loginEmailLabel,
                                labelStyle: TextStyle(color: muted),
                                hintText: s.loginEmailHint,
                                hintStyle: TextStyle(color: muted.withValues(alpha: 0.6)),
                                prefixIcon: Icon(Icons.mail_outline_rounded, size: 18, color: muted),
                                filled: true,
                                fillColor: canvas,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: border),
                                ),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              onSubmitted: (_) => _handlePasswordLogin(),
                              style: TextStyle(color: ink),
                              decoration: InputDecoration(
                                labelText: s.loginPasswordLabel,
                                labelStyle: TextStyle(color: muted),
                                hintText: s.loginPasswordHint,
                                hintStyle: TextStyle(color: muted.withValues(alpha: 0.6)),
                                prefixIcon: Icon(Icons.lock_outline_rounded, size: 18, color: muted),
                                filled: true,
                                fillColor: canvas,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: border),
                                ),
                                isDense: true,
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    size: 18,
                                    color: muted,
                                  ),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handlePasswordLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: PosBrandTheme.logoSapphire,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Text(
                                        s.loginBtnSubmit,
                                        style: const TextStyle(fontWeight: FontWeight.w700),
                                      ),
                              ),
                            ),
                          ],
                          if (isProvisioned || _showManagementGateway) ...[
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: () => setState(() => _showManagementGateway = false),
                              icon: const Icon(Icons.grid_view_rounded, size: 16),
                              label: Text(sw ? 'Rudi kwenye Orodha ya Wahudumu' : 'Back to Staff Grid'),
                            ),
                          ],
                        ],
                      ),
                    ),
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

class _PosKeypadBtn extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final bool isDark;
  final Color? textColor;
  final bool enabled;
  final VoidCallback onTap;

  const _PosKeypadBtn({
    this.label,
    this.icon,
    required this.isDark,
    this.textColor,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = PosBrandTheme.canvas(isDark);
    final brd = PosBrandTheme.border(isDark);
    final ink = PosBrandTheme.ink(isDark);
    final muted = PosBrandTheme.muted(isDark);

    return Material(
      color: enabled ? bg : bg.withValues(alpha: 0.45),
      borderRadius: AppRadius.radiusMd,
      child: InkWell(
        borderRadius: AppRadius.radiusMd,
        onTap: enabled ? onTap : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadius.radiusMd,
            border: Border.all(color: brd),
          ),
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, size: 20, color: enabled ? ink : muted)
              : Text(
                  label ?? '',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: enabled ? (textColor ?? ink) : muted,
                  ),
                ),
        ),
      ),
    );
  }
}
