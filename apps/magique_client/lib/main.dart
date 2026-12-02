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

  const MagiqueClientApp({super.key, this.initialSlice});

  @override
  State<MagiqueClientApp> createState() => _MagiqueClientAppState();
}

class _MagiqueClientAppState extends State<MagiqueClientApp> {
  late final ClientPortalSlice _clientSlice = widget.initialSlice ?? ClientPortalSlice();
  bool _isSwahili = false;

  @override
  void initState() {
    super.initState();
    _clientSlice.addListener(_onSliceChanged);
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
      );
    }

    return MaterialApp(
      title: 'Magique Client Portal',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _ClientScrollBehavior(),
      theme: AppTheme.lightTheme,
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
                    isSwahili ? 'Akaunti Hii Si ya Wateja' : 'Internal Staff Account Detected',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isSwahili
                        ? 'Portal hii ni kwa wateja wa nje pekee. Tafadhali tumia Management Portal au Staff App.'
                        : 'This portal is strictly for external corporate clients. Please sign in at the internal Management Portal.',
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
                    label: Text(isSwahili ? 'Ondoka' : 'Sign Out'),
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
