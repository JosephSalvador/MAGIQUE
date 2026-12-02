import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_ui/magique_ui.dart';
import 'pos_login_screen.dart';
import 'pos_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalFirstStorageService.initialize();
  unawaited(OfflineSyncQueue().initializeAutoSync());
  runApp(const MagiquePosApp());
}

class _PosScrollBehavior extends MaterialScrollBehavior {
  const _PosScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

/// Magique Bar & Hospitality POS Companion App.
class MagiquePosApp extends StatefulWidget {
  final AppState? initialState;

  const MagiquePosApp({super.key, this.initialState});

  @override
  State<MagiquePosApp> createState() => _MagiquePosAppState();
}

class _MagiquePosAppState extends State<MagiquePosApp> {
  late final AppState _appState = widget.initialState ?? AppState();
  late final AuthSessionSlice _session = AuthSessionSlice(_appState);
  late final BarPosSlice _barSlice = BarPosSlice(_appState);

  @override
  void initState() {
    super.initState();
    _appState.addListener(_onStateChanged);
    HardwareScannerService.instance.initialize();
    WorkstationHardwareStore.instance.load();
  }

  @override
  void dispose() {
    if (widget.initialState == null) {
      HardwareScannerService.instance.dispose();
      _appState.dispose();
    }
    _barSlice.dispose();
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
      home = PosLoginScreen(state: _appState);
    } else if (!_session.isRoleAllowedForApp(MagiqueAppTarget.pos)) {
      home = _PosRoleBlockedView(
        persona: _session.currentPersona,
        isSwahili: _session.isSwahili,
        onSignOut: _session.logout,
      );
    } else {
      home = PosShell(state: _appState);
    }

    return MaterialApp(
      title: 'Magique Bar & POS',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _PosScrollBehavior(),
      theme: AppTheme.lightTheme,
      home: home,
    );
  }
}

class _PosRoleBlockedView extends StatelessWidget {
  final RolePersona persona;
  final bool isSwahili;
  final VoidCallback onSignOut;

  const _PosRoleBlockedView({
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
                    isSwahili ? 'Akaunti Hii Si ya Bar & POS' : 'POS Access Not Permitted',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isSwahili
                        ? 'Cheo chako (${persona.title}) hakitumii App ya Bar & POS. Tafadhali tumia Web Portal au Field Ops App.'
                        : 'Your role (${persona.title}) does not operate Bar & POS terminals. Please sign in on the Web Portal or Field Ops App.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: onSignOut,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(isSwahili ? 'Ondoka & Badili Akaunti' : 'Sign Out & Switch Account'),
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
