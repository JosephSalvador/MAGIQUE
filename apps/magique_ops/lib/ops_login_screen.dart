import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';

/// Dedicated Field & Asset Operations Sign-In Screen.
/// Prioritizes fast 4-Digit PIN Terminal switching at the top,
/// with optional Email & Password toggle for managers.
class OpsLoginScreen extends StatefulWidget {
  final AppState state;

  const OpsLoginScreen({super.key, required this.state});

  @override
  State<OpsLoginScreen> createState() => _OpsLoginScreenState();
}

class _OpsLoginScreenState extends State<OpsLoginScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _showPasswordForm = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _openTerminalPin() async {
    await WorkstationTerminalDialog.show(
      context: context,
      state: widget.state,
      terminalCode: 'OPS-FIELD-SHARED',
    );
  }

  Future<void> _handleLogin() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final sw = widget.state.isSwahili;

    if (email.isEmpty || password.isEmpty) {
      AppToast.warning(
        context,
        sw ? 'Weka barua pepe na nywila' : 'Enter email and password',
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
          widget.state.loginWithUserData(user);
        }
      } else {
        AppToast.error(
          context,
          res['error']?.toString() ?? (sw ? 'Imeshindwa kuingia' : 'Sign-in failed'),
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(
          context,
          sw ? 'Tatizo la mtandao' : 'Network error',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);

    return Scaffold(
      backgroundColor: AppColors.workspaceBg,
      body: SafeArea(
        child: Column(
          children: [
            AppUpdateBanner(appId: 'magique-ops', isSwahili: sw),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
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
                              const Flexible(child: MagiqueLogoBadge(size: 38, showText: true, isDark: false)),
                              const SizedBox(width: 8),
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
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.qr_code_scanner_rounded, size: 14, color: AppColors.primaryBlue),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    sw ? 'MAGIQUE VIFAA OPS' : 'MAGIQUE FIELD OPS',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryBlue,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            sw ? 'Ingia kwa PIN' : 'Field Ops Sign In',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Primary 4-Digit PIN Terminal Card/Button
                          SizedBox(
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _openTerminalPin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.dialpad_rounded, size: 20),
                              label: Text(
                                s.loginTerminalBtn,
                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Optional Email/Password Toggle
                          SizedBox(
                            height: 48,
                            child: TextButton.icon(
                              onPressed: () => setState(() => _showPasswordForm = !_showPasswordForm),
                              icon: Icon(
                                _showPasswordForm ? Icons.keyboard_arrow_up_rounded : Icons.lock_outline_rounded,
                                size: 17,
                              ),
                              label: Text(
                                _showPasswordForm
                                    ? (sw ? 'Ficha Nywila' : 'Hide Password')
                                    : s.usePassword,
                              ),
                            ),
                          ),

                          if (_showPasswordForm) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: s.loginEmailLabel,
                                hintText: s.loginEmailHint,
                                prefixIcon: const Icon(Icons.mail_outline_rounded, size: 18),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              onSubmitted: (_) => _handleLogin(),
                              decoration: InputDecoration(
                                labelText: s.loginPasswordLabel,
                                hintText: s.loginPasswordHint,
                                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                isDense: true,
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.sidebarBg,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Text(
                                        s.loginBtnSubmit,
                                        style: const TextStyle(fontWeight: FontWeight.w700),
                                      ),
                              ),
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
