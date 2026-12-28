import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_ui/magique_ui.dart';
import 'pos_brand_theme.dart';
import 'widgets/pos_window_controls.dart';
import 'widgets/pos_pre_login_settings_dialog.dart';

/// Hospitality & Bar POS Sign-In & Shared Terminal Lock Screen.
/// - Unprovisioned terminal: Manager Code + 4-Digit PIN setup (with touch PIN keypad).
/// - Provisioned shared terminal: Night-Bar Split-Screen Staff Grid + Auto-Submit 4-Digit Numpad.
class PosLoginScreen extends StatefulWidget {
  final AppState state;

  const PosLoginScreen({super.key, required this.state});

  @override
  State<PosLoginScreen> createState() => _PosLoginScreenState();
}

class _PosLoginScreenState extends State<PosLoginScreen> {
  final TextEditingController _gatewayCodeCtrl = TextEditingController();
  final TextEditingController _gatewayPinCtrl = TextEditingController();
  bool _isLoading = false;
  bool _showManagementGateway = false;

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
    final status = await platformForceUpdateDesktopPos(
      serverBaseUrl: ApiService.baseUrl,
      currentVersion: AppVersion.version,
    );
    if (!mounted) return;
    if (status == 'LAUNCHED') {
      AppToast.success(
        context,
        sw ? 'Sasisho limethibitishwa (SHA-256)... Programu inajisasisha.' : 'Update verified (SHA-256)... App will restart automatically.',
      );
      return;
    }
    if (status == 'UP_TO_DATE') {
      AppToast.info(
        context,
        sw ? 'POS tayari ina toleo jipya zaidi (v${AppVersion.version}).' : 'POS is already up to date (v${AppVersion.version}).',
      );
      return;
    }
    if (status == 'NO_UPDATE_ON_SERVER') {
      AppToast.info(
        context,
        sw ? 'Hakuna sasisho jipya kwenye server ya ofisini kwa sasa.' : 'No newer POS update is staged on the office server yet.',
      );
      return;
    }
    if (status != null && status.startsWith('ERROR:')) {
      AppToast.error(
        context,
        sw ? 'Sasisho limeshindikana: ${status.substring(6)}' : 'Update failed: ${status.substring(6)}',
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

  String _normalizeEmployeeCode(String raw) {
    final trimmed = raw.trim().toUpperCase();
    if (trimmed.isEmpty) return '';
    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      return trimmed.length < 3 ? 'EMP-${trimmed.padLeft(3, '0')}' : 'EMP-$trimmed';
    }
    return trimmed;
  }

  Future<void> _handleGatewayPinLogin() async {
    final code = _normalizeEmployeeCode(_gatewayCodeCtrl.text);
    final pin = _gatewayPinCtrl.text.trim();
    final sw = widget.state.isSwahili;

    if (code.isEmpty || pin.length != 4) {
      AppToast.warning(
        context,
        sw ? 'Weka namba ya mfanyakazi na PIN ya tarakimu 4' : 'Enter employee code and 4-digit PIN',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await ApiService.terminalPinLogin(
        employeeCodeOrEmail: code,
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
          final alreadyProvisioned = widget.state.posTerminalProvisioned;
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
          final firstToken = (data['token'] ?? data['accessToken'])?.toString();
          final firstRefresh = data['refreshToken']?.toString();
          final defaultRole = (user['roleName'] ?? user['role'] ?? '').toString();
          final normSelected = selected.replaceAll(RegExp(r'[^a-zA-Z]'), '').toLowerCase();
          final normDefault = defaultRole.replaceAll(RegExp(r'[^a-zA-Z]'), '').toLowerCase();

          Map<String, dynamic> sessionUser = user;
          if (normSelected == normDefault && firstToken != null && firstToken.isNotEmpty) {
            ApiService.setSessionTokens(
              accessToken: firstToken,
              refreshToken: firstRefresh,
              userId: user['id']?.toString(),
            );
          } else {
            final authenticated = await ApiService.terminalPinLogin(employeeCodeOrEmail: code,
              pin: pin, terminalCode: widget.state.posTerminalCode,
              terminalBusinessUnitId: widget.state.posBusinessUnitId, selectedRole: selected);
            if (!mounted || authenticated['success'] != true) return;
            sessionUser = (authenticated['data'] as Map)['user'] as Map<String, dynamic>;
          }
          final targetBuId = (alreadyProvisioned && widget.state.posBusinessUnitId != null && widget.state.posBusinessUnitId!.isNotEmpty)
              ? widget.state.posBusinessUnitId
              : sessionUser['businessUnitId']?.toString();
          String? terminalCode = alreadyProvisioned ? widget.state.posTerminalCode : null;
          if (!alreadyProvisioned && targetBuId != null && targetBuId.isNotEmpty) {
            final reg = await ApiService.registerPosTerminal(businessUnitId: targetBuId);
            if (reg['success'] == true && reg['data'] is Map<String, dynamic>) {
              terminalCode = reg['data']['terminalCode']?.toString();
            }
          }
          if (!mounted) return;
          _gatewayPinCtrl.clear();
          widget.state.loginWithUserData(sessionUser);
          if (!alreadyProvisioned && targetBuId != null &&
              targetBuId.isNotEmpty && terminalCode != null && terminalCode.isNotEmpty) {
            await widget.state.provisionPosTerminal(
              terminalCode: terminalCode,
              businessUnitId: targetBuId,
            );
          }
        }
      } else {
        if (res['offlineEligible'] == true) {
          final identity = code.toLowerCase();
          final matches = widget.state.employees.where((e) =>
            e.code.toLowerCase() == identity);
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
          res['error']?.toString() ?? (sw ? 'PIN au namba ya mfanyakazi si sahihi' : 'Invalid code or PIN'),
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
    if (_isLoading || _pin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += digit;
      _pinError = null;
    });
    if (_pin.length == 4) {
      if (_selectedStaff != null) {
        final roles = _posRoles(_selectedStaff!);
        if (roles.length >= 2) {
          setState(() => _awaitingRolePick = true);
        } else {
          _submitStaffPin(selectedRole: roles.firstOrNull, onCloseSheet: onCloseSheet);
        }
      } else {
        _submitQuickPin(onCloseSheet: onCloseSheet);
      }
    }
  }

  Future<void> _submitQuickPin({VoidCallback? onCloseSheet}) async {
    if (_pin.length != 4) return;
    final sw = widget.state.isSwahili;
    setState(() {
      _isLoading = true;
      _pinError = null;
      _awaitingRolePick = false;
    });

    try {
      final res = await ApiService.terminalQuickPinLogin(
        pin: _pin,
        terminalCode: widget.state.posTerminalCode,
        terminalBusinessUnitId: widget.state.posBusinessUnitId,
        applySession: false,
      );
      if (!mounted) return;
      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        if (user == null) {
          setState(() {
            _pin = '';
            _pinError = sw ? 'Imeshindwa kusoma akaunti.' : 'Could not load staff account.';
          });
          return;
        }
        final roles = <String>{
          if ((user['roleName'] ?? user['roleTitle']) is String)
            (user['roleName'] ?? user['roleTitle']) as String,
          ...((user['secondaryRoles'] as List?) ?? const []).whereType<String>(),
        }.where(_isPosRole).toList();
        String? selected;
        if (roles.length > 1) {
          selected = await showDialog<String>(
            context: context,
            builder: (dialog) => SimpleDialog(
              title: Text(sw ? 'Chagua jukumu la POS' : 'Choose POS role'),
              children: [
                for (final role in roles)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(dialog, role),
                    child: Text(_friendlyRoleLabel(role, sw)),
                  ),
              ],
            ),
          );
          if (selected == null || !mounted) {
            setState(() => _pin = '');
            return;
          }
        } else if (roles.length == 1) {
          selected = roles.first;
        }

        final firstToken = (data['token'] ?? data['accessToken'])?.toString();
        final firstRefresh = data['refreshToken']?.toString();
        final defaultRole = (user['roleName'] ?? user['role'] ?? '').toString();
        final normSelected = (selected ?? '').replaceAll(RegExp(r'[^a-zA-Z]'), '').toLowerCase();
        final normDefault = defaultRole.replaceAll(RegExp(r'[^a-zA-Z]'), '').toLowerCase();

        Map<String, dynamic> sessionUser = user;
        if (selected == null || normSelected == normDefault) {
          if (firstToken != null && firstToken.isNotEmpty) {
            ApiService.setSessionTokens(
              accessToken: firstToken,
              refreshToken: firstRefresh,
              userId: user['id']?.toString(),
            );
          }
        } else {
          final empCode = (user['employeeCode'] ?? user['email'] ?? '').toString();
          final reauth = await ApiService.terminalPinLogin(
            employeeCodeOrEmail: empCode,
            pin: _pin,
            terminalCode: widget.state.posTerminalCode,
            terminalBusinessUnitId: widget.state.posBusinessUnitId,
            selectedRole: selected,
          );
          if (!mounted || reauth['success'] != true) {
            setState(() {
              _pin = '';
              _pinError = reauth['error']?.toString() ?? (sw ? 'Imeshindwa kubadili jukumu.' : 'Role switch failed.');
            });
            return;
          }
          sessionUser = (reauth['data'] as Map)['user'] as Map<String, dynamic>;
        }

        final userId = sessionUser['id']?.toString() ?? '';
        if (userId.isNotEmpty) {
          unawaited(widget.state.recordPosStaffUsage(userId));
          unawaited(BarOfflineTill.instance.cacheLoginProfile(userId, sessionUser).catchError((Object _) {}));
        }
        onCloseSheet?.call();
        if (!mounted) return;
        widget.state.loginWithUserData(sessionUser);
        return;
      }

      setState(() {
        _pin = '';
        _pinError = res['error']?.toString() ??
            (sw ? 'PIN haijatambulika. Gusa jina lako kushoto au jaribu tena.' : 'PIN not recognized. Tap your name or try again.');
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _pin = '';
          _pinError = sw ? 'Server ya ofisi haifikiki.' : 'Office server unreachable.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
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

      // Skip pre-server Dart Argon2id + Credential Manager read in Office LAN mode
      // so LAN logins hit the server immediately over the persistent keep-alive connection.
      if (!kIsWeb && !ApiService.isOfficeLanMode) {
        try {
          final cached = await BarOfflineTill.instance.offlineLogin(staff.id, _pin, selectedRole: cleanSelectedRole);
          if (cached != null && mounted) {
            unawaited(widget.state.recordPosStaffUsage(staff.id));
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
        unawaited(widget.state.recordPosStaffUsage(staff.id));
        onCloseSheet?.call();
        if (user != null) {
          unawaited(BarOfflineTill.instance.cacheLoginProfile(staff.id, user).catchError((Object _) {}));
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
                  onPressed: () => setState(() => _showManagementGateway = true),
                  icon: const Icon(Icons.admin_panel_settings_rounded, size: 18),
                  label: const Text('Portal'),
                ),
                IconButton(tooltip: sw ? 'Mipangilio ya Kifaa' : 'Device Settings',
                  onPressed: () => PosPreLoginSettingsDialog.show(context, state: widget.state),
                  icon: Icon(Icons.settings_outlined, color: accent)),
                IconButton(tooltip: sw ? 'Sasisha POS Sasa' : 'Force Update POS',
                  onPressed: _forceUpdateWithoutLogin, icon: const Icon(Icons.system_update_alt_rounded)),
                PosMinimizeButton(isSwahili: sw, iconColor: accent),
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
                  String.fromEnvironment('OFFICE_SERVER_URL') != '' ? 'Magique POS Office 2.5.1' : 'Magique POS',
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
            tooltip: sw ? 'Mipangilio ya Kifaa' : 'Device Settings',
            icon: Icon(Icons.settings_outlined, color: accent, size: 20),
            onPressed: () => PosPreLoginSettingsDialog.show(context, state: widget.state),
          ),
          IconButton(
            tooltip: sw ? 'Sasisha POS Sasa' : 'Force Update POS',
            icon: Icon(
              Icons.system_update_alt_rounded,
              color: accent,
              size: 20,
            ),
            onPressed: _forceUpdateWithoutLogin,
          ),
          PosMinimizeButton(isSwahili: sw, iconColor: accent),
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
                staff != null ? Icons.person_rounded : Icons.dialpad_rounded,
                color: accent,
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
                          : (sw ? 'Ingiza PIN moja kwa moja' : 'Enter 4-digit PIN directly'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PosBrandTheme.ink(isDark),
                      ),
                    ),
                    Text(
                      staff != null
                          ? (sw ? 'Weka PIN ya tarakimu 4' : 'Enter 4-digit PIN (auto-login)')
                          : (sw ? 'Au gusa jina lako kushoto' : 'Or tap your name on the left'),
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
                enabled: !_isLoading,
                onTap: () => onDigit(d),
              ),
            _PosKeypadBtn(
              label: 'CLR',
              isDark: isDark,
              textColor: Colors.redAccent,
              enabled: !_isLoading,
              onTap: onClear,
            ),
            _PosKeypadBtn(
              label: '0',
              isDark: isDark,
              enabled: !_isLoading,
              onTap: () => onDigit('0'),
            ),
            _PosKeypadBtn(
              icon: Icons.backspace_outlined,
              isDark: isDark,
              enabled: !_isLoading,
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
                                    tooltip: sw ? 'Mipangilio ya Kifaa' : 'Device Settings',
                                    icon: Icon(Icons.settings_outlined, color: accent, size: 20),
                                    onPressed: () => PosPreLoginSettingsDialog.show(context, state: widget.state),
                                  ),
                                  IconButton(
                                    tooltip: sw ? 'Sasisha POS Sasa' : 'Force Update POS',
                                    icon: Icon(
                                      Icons.system_update_alt_rounded,
                                      color: accent,
                                      size: 20,
                                    ),
                                    onPressed: _forceUpdateWithoutLogin,
                                  ),
                                  PosMinimizeButton(isSwahili: sw, iconColor: accent),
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
                          if (!isProvisioned) ...[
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
                          TextField(
                            controller: _gatewayCodeCtrl,
                            textCapitalization: TextCapitalization.characters,
                            style: TextStyle(color: ink),
                            decoration: InputDecoration(
                              labelText: sw ? 'Namba ya Mfanyakazi' : 'Employee Code',
                              labelStyle: TextStyle(color: muted),
                              hintText: sw ? 'mf. EMP-1001 au OWNER-001' : 'e.g. EMP-1001 or OWNER-001',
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
                            onChanged: (val) {
                              if (val.length == 4 && _gatewayCodeCtrl.text.trim().isNotEmpty && !_isLoading) {
                                _handleGatewayPinLogin();
                              }
                            },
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
