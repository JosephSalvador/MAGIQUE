import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_core/core/services/local_first_storage_service.dart';
import 'package:magique_core/core/services/offline_sync_queue.dart';
import 'package:magique_hardware/services/workstation_hardware_store.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_core/l10n/generated/app_localizations.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/pending_activation_screen.dart';
import 'features/bar/guest/guest_qr_hub_screen.dart';
import 'features/shell/main_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalFirstStorageService.initialize();
  unawaited(OfflineSyncQueue().initializeAutoSync());
  runApp(const MagiqueBusinessOsApp());
}

/// Enables smooth click-drag scrolling with mouse, trackpad, touch, and stylus
/// across Mobile, Desktop, and Web (especially for horizontal tables & chip strips).
class MagiqueScrollBehavior extends MaterialScrollBehavior {
  const MagiqueScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

class MagiqueBusinessOsApp extends StatefulWidget {
  const MagiqueBusinessOsApp({super.key});

  @override
  State<MagiqueBusinessOsApp> createState() => _MagiqueBusinessOsAppState();
}

class _MagiqueBusinessOsAppState extends State<MagiqueBusinessOsApp> {
  final AppState _appState = AppState();

  @override
  void initState() {
    super.initState();
    _appState.addListener(_onStateChanged);
    unawaited(_appState.loadAppAppearance());
    // Initialize Global Zero-Click Hardware Barcode Gun Listener & persisted workstation profile
    HardwareScannerService.instance.initialize();
    WorkstationHardwareStore.instance.load();
  }

  @override
  void dispose() {
    HardwareScannerService.instance.dispose();
    _appState.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  String? _resolvePublicGuestQrToken() {
    final uri = Uri.base;
    final qp = uri.queryParameters['table'] ?? uri.queryParameters['qr'];
    if (qp != null && qp.trim().isNotEmpty) return qp.trim();
    if (uri.pathSegments.length >= 2 && uri.pathSegments[0] == 't') {
      return uri.pathSegments[1].trim();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final publicQrToken = _resolvePublicGuestQrToken();
    return MaterialApp(
      title: 'Magique Business OS',
      debugShowCheckedModeBanner: false,
      locale: _appState.currentLocale,
      supportedLocales: MagiqueL10n.supportedLocales,
      localizationsDelegates: MagiqueL10n.localizationsDelegates,
      scrollBehavior: const MagiqueScrollBehavior(),
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _appState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: publicQrToken != null && publicQrToken.isNotEmpty
          ? GuestQrHubScreen(qrToken: publicQrToken)
          : (!_appState.isLoggedIn
              ? LoginScreen(state: _appState)
              : (_appState.currentPersona.accountStatus == AccountStatus.pendingActivation
                  ? PendingActivationScreen(state: _appState)
                  : MainShell(state: _appState))),
    );
  }
}
