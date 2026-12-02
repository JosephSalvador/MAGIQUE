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

    if (email.isEmpty || password.isEmpty) {
      AppToast.warning(
        context,
        sw ? 'Ingiza barua pepe na nenosiri.' : 'Please enter your billing email and password.',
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
            await widget.clientSlice.refreshFromApi();
          }
        }
      } else {
        AppToast.error(
          context,
          res['error']?.toString() ?? (sw ? 'Imeshindwa kuingia.' : 'Invalid credentials.'),
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(
          context,
          sw ? 'Server haipatikani.' : 'Unable to reach Magique Client server.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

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
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          style: ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            textStyle: WidgetStateProperty.all(
                              const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                          segments: const [
                            ButtonSegment(value: false, label: Text('EN')),
                            ButtonSegment(value: true, label: Text('SW')),
                          ],
                          selected: {sw},
                          onSelectionChanged: (sel) => widget.onLanguageChanged(sel.first),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.purpleTint,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.domain_verification_outlined, size: 14, color: AppColors.purpleAccent),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'MAGIQUE CLIENT PORTAL',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.purpleAccent,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      sw ? 'Akaunti ya Mteja' : 'Corporate Client Sign In',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sw
                          ? 'Angalia ankara zako, pro-forma, risiti za malipo, na taarifa ya akaunti.'
                          : 'Access your tax invoices, pro-formas, payment receipts, and account statements.',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: sw ? 'Barua Pepe ya Malipo' : 'Billing Email',
                        hintText: 'accounts@company.co.tz',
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
                        labelText: sw ? 'Nenosiri' : 'Password',
                        hintText: '••••••••',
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
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _handleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              sw ? 'Ingia Kwenye Akaunti' : 'Sign In to Client Portal',
                              style: const TextStyle(fontWeight: FontWeight.w700),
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
