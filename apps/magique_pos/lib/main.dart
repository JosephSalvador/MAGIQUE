import 'dart:async';
import 'widgets/pos_window_frame.dart';
import 'dart:ui' show PointerDeviceKind;
import 'package:magique_core/core/services/pos_startup_connection.dart';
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
import 'widgets/pos_pre_login_settings_dialog.dart';
import 'widgets/pos_touch_keyboard.dart';

/// Recorded startup connection timing in milliseconds for before/after verification.
int? lastPosStartupDurationMs;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _PosStartup());
}

class _PosStartup extends StatefulWidget {
  const _PosStartup();
  @override
  State<_PosStartup> createState() => _PosStartupState();
}

class _PosStartupState extends State<_PosStartup> {
  String _stage = 'Inaandaa Magique POS... / Preparing Magique POS...';
  String? _failure;
  bool _ready = false;
  final Stopwatch _watch = Stopwatch();
  AppState? _startupSettings;

  @override
  void dispose() {
    _startupSettings?.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialize());
    });
  }

  Future<void> _initialize() async {
    _watch
      ..reset()
      ..start();
    setState(() {
      _failure = null;
      _stage = 'Inaandaa settings na muunganisho... / Loading settings & connecting...';
    });
    try {
      const officeServer = String.fromEnvironment('OFFICE_SERVER_URL');
      await Future.wait([
        if (officeServer.isNotEmpty)
          ApiService.savePosServerAddress(officeServer)
        else
          ApiService.loadPosServerAddress(),
        LocalFirstStorageService.initialize(),
        WorkstationHardwareStore.instance.load(),
      ]);
      BarOfflineTill.instance.localMode = false;
      try {
        await BarOfflineTill.instance.clearStaleStockAllocations();
      } catch (_) {}
      unawaited(OfflineSyncQueue().initializeAutoSync());
      if (!mounted) return;
      setState(() => _stage = 'Inaunganisha kwenye server... / Connecting to server...');

      // Proceed IMMEDIATELY once server check succeeds — NO artificial 3s / 2s delays!
      final failure = await checkPosStartupServer(ApiService.baseUrl);
      if (!mounted) return;
      if (failure != null) {
        _watch.stop();
        lastPosStartupDurationMs = _watch.elapsedMilliseconds;
        setState(() => _failure = failure);
        return;
      }
      _watch.stop();
      lastPosStartupDurationMs = _watch.elapsedMilliseconds;
      if (mounted) setState(() => _ready = true);
    } catch (error, stack) {
      _watch.stop();
      lastPosStartupDurationMs = _watch.elapsedMilliseconds;
      debugPrint('POS STARTUP FAILED: $_stage: $error');
      debugPrintStack(stackTrace: stack);
      if (mounted) {
        setState(() => _failure = error is FormatException
            ? 'Settings zilizohifadhiwa kwenye POS hazisomeki. / Saved POS settings could not be read.'
            : 'App imeshindwa katika hatua: $_stage. Maelezo: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const MagiquePosApp();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => PosWindowFrame(child: child ?? const SizedBox.shrink()),
      home: Builder(
        builder: (innerCtx) => Scaffold(
          appBar: AppBar(
            title: const Text('Magique POS Office 2.5.0', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            actions: [
              TextButton.icon(
                onPressed: () => PosPreLoginSettingsDialog.show(innerCtx, state: _startupSettings ??= AppState(posMode: true)),
                icon: const Icon(Icons.settings_rounded),
                label: const Text('Settings / Mipangilio'),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: _failure == null
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('Magique POS Office 2.5.0',
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 20),
                        const CircularProgressIndicator(),
                        const SizedBox(height: 20),
                        Text(_stage, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                        const SizedBox(height: 10),
                        Text(ApiService.baseUrl, style: const TextStyle(color: Colors.black54)),
                      ]),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.orange),
                          const SizedBox(height: 12),
                          const Text('Magique POS haijaweza kuunganisha / Connection Failed',
                              textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          SelectableText(_failure!, textAlign: TextAlign.center),
                          const SizedBox(height: 18),
                          Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
                            ElevatedButton.icon(
                              onPressed: _initialize,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Jaribu tena / Retry'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => PosPreLoginSettingsDialog.show(innerCtx, state: _startupSettings ??= AppState(posMode: true)),
                              icon: const Icon(Icons.settings_rounded),
                              label: const Text('Settings / Mipangilio'),
                            ),
                            TextButton(
                              onPressed: () => setState(() => _ready = true),
                              child: const Text('Endelea Offline / Continue Offline'),
                            ),
                          ]),
                        ]),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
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
      if (!ApiService.isOfficeLanMode) {
        await BarOfflineTill.instance.refreshPrepared();
      }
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

  late final AppState _appState = widget.initialState ?? AppState(posMode: true);
  late final AuthSessionSlice _session = AuthSessionSlice(_appState);
  late final BarPosSlice _barSlice = BarPosSlice(_appState);

  @override
  void initState() {
    super.initState();
    HardwareScannerService.instance.initialize();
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
          title: 'Magique POS Office 2.2.2',
          debugShowCheckedModeBanner: false,
          locale: _appState.currentLocale,
          supportedLocales: MagiqueL10n.supportedLocales,
          localizationsDelegates: MagiqueL10n.localizationsDelegates,
          scrollBehavior: const _PosScrollBehavior(),
          builder: (context, child) => PosWindowFrame(child: PosTouchKeyboard(child: child ?? const SizedBox.shrink())),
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
