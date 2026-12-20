import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';
import 'client_login_screen.dart';
import 'client_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalFirstStorageService.initialize();
  runApp(const MagiqueClientApp());
}

class _ClientScrollBehavior extends MaterialScrollBehavior {
  const _ClientScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

/// Magique External Client Portal & Mobile App.
class MagiqueClientApp extends StatefulWidget {
  final ClientPortalSlice? initialSlice;
  final bool initialSwahili;

  const MagiqueClientApp({
    super.key,
    this.initialSlice,
    this.initialSwahili = true,
  });

  @override
  State<MagiqueClientApp> createState() => _MagiqueClientAppState();
}

class _MagiqueClientAppState extends State<MagiqueClientApp> {
  late final ClientPortalSlice _clientSlice = widget.initialSlice ?? ClientPortalSlice();
  late bool _isSwahili = widget.initialSwahili;
  bool _isDarkMode = true;

  @override
  void initState() {
    super.initState();
    _clientSlice.addListener(_onSliceChanged);
    unawaited(_loadThemePreference());
  }

  Future<void> _loadThemePreference() async {
    _isDarkMode = await LocalFirstStorageService.loadAppDarkMode();
    if (mounted) setState(() {});
  }

  Future<void> _toggleTheme() async {
    setState(() => _isDarkMode = !_isDarkMode);
    await LocalFirstStorageService.saveAppDarkMode(_isDarkMode);
  }

  @override
  void dispose() {
    _clientSlice.removeListener(_onSliceChanged);
    if (widget.initialSlice == null) {
      _clientSlice.dispose();
    }
    super.dispose();
  }

  void _onSliceChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (!_clientSlice.isLoggedIn) {
      home = ClientLoginScreen(
        clientSlice: _clientSlice,
        isSwahili: _isSwahili,
        onLanguageChanged: (sw) => setState(() => _isSwahili = sw),
      );
    } else if (!_clientSlice.isExternalClientUser) {
      home = _ClientRoleBlockedView(
        isSwahili: _isSwahili,
        onSignOut: _clientSlice.logout,
      );
    } else {
      home = ClientShell(
        clientSlice: _clientSlice,
        isSwahili: _isSwahili,
        onLanguageChanged: (sw) => setState(() => _isSwahili = sw),
        isDarkMode: _isDarkMode,
        onToggleTheme: _toggleTheme,
      );
    }

    return MaterialApp(
      title: 'Magique Client Portal',
      debugShowCheckedModeBanner: false,
      locale: Locale(_isSwahili ? 'sw' : 'en'),
      supportedLocales: MagiqueL10n.supportedLocales,
      localizationsDelegates: MagiqueL10n.localizationsDelegates,
      scrollBehavior: const _ClientScrollBehavior(),
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: home,
    );
  }
}

class _ClientRoleBlockedView extends StatelessWidget {
  final bool isSwahili;
  final VoidCallback onSignOut;

  const _ClientRoleBlockedView({
    required this.isSwahili,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(isSwahili ? AppLanguage.swahili : AppLanguage.english);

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
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: TrafficLightTone.red.background,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.lock_person_rounded,
                      size: 30,
                      color: TrafficLightTone.red.foreground,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isSwahili ? 'Akaunti ya Wafanyakazi' : 'Staff Account',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isSwahili ? 'Tumia Mfumo wa Wafanyakazi' : 'Use Staff Portal',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: onSignOut,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: Text(
                        s.signOutTooltip,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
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
