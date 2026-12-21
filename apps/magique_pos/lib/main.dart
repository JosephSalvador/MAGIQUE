import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_ui/magique_ui.dart';
import 'pos_brand_theme.dart';
import 'pos_login_screen.dart';
import 'pos_shell.dart';
import 'printer_test_agent.dart';
import 'widgets/pos_touch_keyboard.dart';
import 'pos_startup.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PosStartup(initialize: () async {
    await ApiService.loadPosServerAddress();
    await LocalFirstStorageService.initialize();
    unawaited(OfflineSyncQueue().initializeAutoSync());
  }, child: const MagiquePosApp()));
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
  final _printerTestAgent = PrinterTestAgent();
  Timer? _printerTestTimer;
  bool _syncingTill = false;
  int _rosterRevision = -1;

  Future<void> _syncTill() async {
    if (kIsWeb || _syncingTill) return;
    _syncingTill = true;
    try {
      if ((await BarOfflineTill.instance.entries()).any((e) => !e.acknowledged)) {
        await BarOfflineTill.instance.sync();
      }
      await BarOfflineTill.instance.refreshPrepared();
      final till = BarOfflineTill.instance;
      if (_rosterRevision != till.rosterRevision) {
        for (final roster in till.preparedRosters.values) {
          await _appState.cachePreparedPosStaff(roster);
        }
        _rosterRevision = till.rosterRevision;
      }
    } catch (_) {
      // Keep unacknowledged entries on disk and retry on the next tick.
    } finally {
      _syncingTill = false;
    }
  }
  late final AppState _appState = widget.initialState ?? AppState();
  late final AuthSessionSlice _session = AuthSessionSlice(_appState);
  late final BarPosSlice _barSlice = BarPosSlice(_appState);

  @override
  void initState() {
    super.initState();
    HardwareScannerService.instance.initialize();
    WorkstationHardwareStore.instance.load();
    _printerTestTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_session.isLoggedIn) unawaited(_printerTestAgent.poll());
      unawaited(_syncTill());
    });
    unawaited(_appState.loadPosTerminalConfig());
  }

  @override
  void dispose() {
    _printerTestTimer?.cancel();
    if (widget.initialState == null) {
      HardwareScannerService.instance.dispose();
      _appState.dispose();
    }
    _barSlice.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        return MaterialApp(
          title: 'Magique POS',
          debugShowCheckedModeBanner: false,
          locale: _appState.currentLocale,
          supportedLocales: MagiqueL10n.supportedLocales,
          localizationsDelegates: MagiqueL10n.localizationsDelegates,
          scrollBehavior: const _PosScrollBehavior(),
          builder: (context, child) => PosTouchKeyboard(child: child ?? const SizedBox.shrink()),
          theme: PosBrandTheme.buildTheme(isDark: false),
          darkTheme: PosBrandTheme.buildTheme(isDark: true),
          themeMode: _appState.isPosDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: !_session.isLoggedIn
              ? PosLoginScreen(state: _appState)
              : !_session.isRoleAllowedForApp(MagiqueAppTarget.pos)
                  ? _PosRoleBlockedView(
                      persona: _session.currentPersona,
                      language: _appState.currentLanguage,
                      onSignOut: _session.logout,
                    )
                  : PosShell(state: _appState),
        );
      },
    );
  }
}

class _PosRoleBlockedView extends StatelessWidget {
  final RolePersona persona;
  final AppLanguage language;
  final VoidCallback onSignOut;

  const _PosRoleBlockedView({
    required this.persona,
    required this.language,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(language);
    final sw = s.isSwahili;

    return Scaffold(
      backgroundColor: AppColors.workspaceBg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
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
                    sw ? 'Kwa Baa Pekee' : 'POS Access Only',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    persona.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onSignOut,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: Text(s.signOutTooltip),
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
