import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_ui/magique_ui.dart';
import 'ops_login_screen.dart';
import 'ops_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalFirstStorageService.initialize();
  unawaited(OfflineSyncQueue().initializeAutoSync());
  runApp(const MagiqueOpsApp());
}

class _OpsScrollBehavior extends MaterialScrollBehavior {
  const _OpsScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

/// Magique Field & Asset Operations Companion App.
class MagiqueOpsApp extends StatefulWidget {
  final AppState? initialState;

  const MagiqueOpsApp({super.key, this.initialState});

  @override
  State<MagiqueOpsApp> createState() => _MagiqueOpsAppState();
}

class _MagiqueOpsAppState extends State<MagiqueOpsApp> {
  late final AppState _appState = widget.initialState ?? AppState();
  late final AuthSessionSlice _session = AuthSessionSlice(_appState);
  late final AssetsOpsSlice _opsSlice = AssetsOpsSlice(_appState);

  @override
  void initState() {
    super.initState();
    _appState.addListener(_onStateChanged);
    unawaited(_appState.loadAppAppearance());
    HardwareScannerService.instance.initialize();
    WorkstationHardwareStore.instance.load();
  }

  @override
  void dispose() {
    if (widget.initialState == null) {
      HardwareScannerService.instance.dispose();
      _appState.dispose();
    }
    _opsSlice.dispose();
    _session.dispose();
    _appState.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (!_session.isLoggedIn) {
      home = OpsLoginScreen(state: _appState);
    } else if (!_session.isRoleAllowedForApp(MagiqueAppTarget.ops)) {
      home = _OpsRoleBlockedView(
        persona: _session.currentPersona,
        isSwahili: _session.isSwahili,
        onSignOut: _session.logout,
      );
    } else {
      home = OpsShell(state: _appState);
    }

    return MaterialApp(
      title: 'Magique Field & Asset Ops',
      debugShowCheckedModeBanner: false,
      locale: _appState.currentLocale,
      supportedLocales: MagiqueL10n.supportedLocales,
      localizationsDelegates: MagiqueL10n.localizationsDelegates,
      scrollBehavior: const _OpsScrollBehavior(),
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _appState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: home,
    );
  }
}

class _OpsRoleBlockedView extends StatelessWidget {
  final RolePersona persona;
  final bool isSwahili;
  final VoidCallback onSignOut;

  const _OpsRoleBlockedView({
    required this.persona,
    required this.isSwahili,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.workspaceBg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_person_outlined, size: 44, color: AppColors.warningAmber),
                  const SizedBox(height: 14),
                  Text(
                    isSwahili ? 'Huruhusiwi Hapa' : 'Access Restricted',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isSwahili
                        ? '${persona.title} · Tumia POS au Portal'
                        : '${persona.title} · Use POS or Portal',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: onSignOut,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: Text(isSwahili ? 'Ondoka' : 'Sign Out'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
