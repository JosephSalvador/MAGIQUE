import 'package:flutter/material.dart';
import 'core/models/app_models.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/pending_activation_screen.dart';
import 'features/shell/main_shell.dart';

void main() {
  runApp(const MagiqueBusinessOsApp());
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
  }

  @override
  void dispose() {
    _appState.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Magique Business OS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: !_appState.isLoggedIn
          ? LoginScreen(state: _appState)
          : (_appState.currentPersona.accountStatus == AccountStatus.pendingActivation
              ? PendingActivationScreen(state: _appState)
              : MainShell(state: _appState)),
    );
  }
}
