import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';

/// Dedicated External Corporate Client Sign-In Screen.
/// Strictly isolated from internal staff Terminal PIN or Google Workspace staff onboarding.
class ClientLoginScreen extends StatefulWidget {
  final ClientPortalSlice clientSlice;
  final bool isSwahili;
  final ValueChanged<bool> onLanguageChanged;

  const ClientLoginScreen({
    super.key,
    required this.clientSlice,
    required this.isSwahili,
    required this.onLanguageChanged,
  });

  @override
  State<ClientLoginScreen> createState() => _ClientLoginScreenState();
}

class _ClientLoginScreenState extends State<ClientLoginScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final sw = widget.isSwahili;
    final lang = sw ? AppLanguage.swahili : AppLanguage.english;
    final s = AppStrings.of(lang);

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
          widget.clientSlice.setAuthenticatedUser(user);
          if (widget.clientSlice.isExternalClientUser) {
            await widget.clientSlice.refreshFromApi(language: lang);
            if (!mounted) return;
            final syncErr = widget.clientSlice.localizedError(lang);
            if (syncErr != null) {
              AppToast.error(context, syncErr);
            }
          }
        }
      } else {
        AppToast.error(
          context,
          res['error']?.toString() ?? (sw ? 'Taarifa si sahihi' : 'Wrong login'),
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(context, s.clientNetworkError);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final s = AppStrings.of(sw ? AppLanguage.swahili : AppLanguage.english);

    return Scaffold(
      backgroundColor: AppColors.workspaceBg,
      body: SafeArea(
        child: Column(
          children: [
            AppUpdateBanner(appId: 'magique-client', isSwahili: sw),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: AppRadius.radiusXl,
                        border: Border.all(color: AppColors.borderLight),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: MagiqueLogoBadge(size: 36, showText: true, isDark: false),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 48,
                                child: SegmentedButton<bool>(
                                  showSelectedIcon: false,
                                  style: ButtonStyle(
                                    minimumSize: WidgetStateProperty.all(const Size(48, 48)),
                                    textStyle: WidgetStateProperty.all(
                                      const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                  segments: const [
                                    ButtonSegment(value: false, label: Text('EN')),
                                    ButtonSegment(value: true, label: Text('SW')),
                                  ],
                                  selected: {sw},
                                  onSelectionChanged: (sel) => widget.onLanguageChanged(sel.first),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.receipt_long_rounded, size: 15, color: AppColors.primaryBlue),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'MAGIQUE CLIENT PORTAL',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryBlue,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            sw ? 'Ingia Mteja' : 'Client Sign In',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: s.loginEmailLabel,
                              hintText: 'accounts@company.co.tz',
                              prefixIcon: const Icon(Icons.mail_outline_rounded, size: 20),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passwordCtrl,
                            obscureText: _obscurePassword,
                            onSubmitted: (_) => _handleLogin(),
                            decoration: InputDecoration(
                              labelText: s.loginPasswordLabel,
                              hintText: '••••••••',
                              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword ? s.loginShow : s.loginHide,
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                icon: Icon(
                                  _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _handleLogin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.login_rounded, size: 20),
                              label: Text(
                                s.loginBtnSubmit,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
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
