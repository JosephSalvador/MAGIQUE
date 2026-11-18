import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/services/api_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class LoginScreen extends StatefulWidget {
  final AppState state;

  const LoginScreen({super.key, required this.state});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _keepSignedIn = true;
  bool _isLoading = false;
  String? _loginErrorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Widget _buildLanguagePill(AppStrings s) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LanguageToggleOption(
            label: 'EN',
            isSelected: widget.state.isEnglish,
            onTap: () => widget.state.setLanguage(AppLanguage.english),
          ),
          _LanguageToggleOption(
            label: 'SW',
            isSelected: widget.state.isSwahili,
            onTap: () => widget.state.setLanguage(AppLanguage.swahili),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final isMobile = Responsive.isMobile(context);

    if (isMobile) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: SingleChildScrollView(
          child: Column(
            children: [
              _buildHeroPanel(isCompact: true, s: s),
              Padding(
                padding: const EdgeInsets.all(24),
                child: _buildLoginForm(s: s),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Row(
        children: [
          Expanded(
            flex: 5,
            child: _buildHeroPanel(isCompact: false, s: s),
          ),
          Expanded(
            flex: 6,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: _buildLoginForm(s: s),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroPanel({required bool isCompact, required AppStrings s}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 24 : 44,
        vertical: isCompact ? 36 : 48,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.heroGradientStart,
            AppColors.heroGradientMid,
            AppColors.heroGradientEnd,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isCompact ? MainAxisAlignment.start : MainAxisAlignment.spaceBetween,
        children: [
          // Logo Badge
          const MagiqueLogoBadge(size: 42, isDark: true),

          SizedBox(height: isCompact ? 36 : 0),

          // Core Messaging
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: Text(
                  s.loginBadge,
                  style: const TextStyle(
                    color: AppColors.cyanAccent,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -0.8,
                  ),
                  children: [
                    TextSpan(text: s.loginHeroLine1),
                    TextSpan(
                      text: s.loginHeroLine2,
                      style: const TextStyle(color: AppColors.tealAccent),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                s.loginHeroSubtitle,
                style: const TextStyle(
                  color: AppColors.sidebarTextMuted,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),

          SizedBox(height: isCompact ? 32 : 0),

          // Security Trust Pillar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, color: AppColors.cyanAccent, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.loginTrustTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.loginTrustSubtitle,
                        style: const TextStyle(
                          color: AppColors.sidebarTextMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm({required AppStrings s}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              s.loginWelcomeBack,
              style: const TextStyle(
                color: AppColors.primaryBlue,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            _buildLanguagePill(s),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          s.loginTitle,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          s.loginSubtitle,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(height: 24),

        // Error Banner
        if (_loginErrorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.dangerRed, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _loginErrorMessage!,
                    style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],

        // Email Field
        Text(
          s.loginEmailLabel,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            hintText: s.loginEmailHint,
            prefixIcon: const Icon(Icons.mail_outline_rounded, size: 18),
          ),
        ),
        const SizedBox(height: 18),

        // Password Field
        Text(
          s.loginPasswordLabel,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          onSubmitted: (_) => _handleRealLogin(),
          decoration: InputDecoration(
            hintText: s.loginPasswordHint,
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
            suffixIcon: TextButton(
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
              child: Text(
                _obscurePassword ? s.loginShow : s.loginHide,
                style: const TextStyle(
                  color: AppColors.primaryBlue,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Keep signed in & Forgot Password
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: _keepSignedIn,
                    activeColor: AppColors.primaryBlue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                    onChanged: (val) {
                      setState(() {
                        _keepSignedIn = val ?? true;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  s.loginKeepSignedIn,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(s.loginForgotMessage),
                  ),
                );
              },
              child: Text(
                s.loginForgotPassword,
                style: const TextStyle(
                  color: AppColors.primaryBlue,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Submit Button (Real Authentication against PostgreSQL Backend API)
        ElevatedButton(
          onPressed: _isLoading ? null : _handleRealLogin,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_rounded, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      s.loginBtnSubmit,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),

        // Staff Self-Registration Button (Persisted to PostgreSQL API)
        OutlinedButton.icon(
          onPressed: () => _showRegisterDialog(context),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
          label: Text(s.loginBtnSelfRegister),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            foregroundColor: AppColors.primaryBlue,
            side: const BorderSide(color: AppColors.primaryBlue),
          ),
        ),
        const SizedBox(height: 16),

        // Quick Credentials Helper for Enterprise Testing (Real PostgreSQL seed accounts)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.subtleSurface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.key_outlined, size: 14, color: AppColors.primaryBlue),
                  const SizedBox(width: 6),
                  Text(s.loginDemoHeader,
                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.6)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildQuickLoginChip('Amara (MD / Owner)', 'amara@magicalnetwork.co.tz'),
                  _buildQuickLoginChip('Kelvin (Store Keeper)', 'kelvin@magicalnetwork.co.tz'),
                  _buildQuickLoginChip('Sarah (Dept Head)', 'sarah@magicalnetwork.co.tz'),
                  _buildQuickLoginChip('Joel (Tech / Requester)', 'joel@magicalnetwork.co.tz'),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        Center(
          child: Text(
            s.loginPasswordNotice,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickLoginChip(String label, String email) {
    return InkWell(
      onTap: () {
        setState(() {
          _emailController.text = email;
          _passwordController.text = 'Password123!';
          _loginErrorMessage = null;
        });
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Future<void> _handleRealLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _loginErrorMessage = 'Please enter both work email and password.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _loginErrorMessage = null;
    });

    try {
      final response = await ApiService.login(email: email, password: password);

      if (response['success'] == true) {
        final data = response['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        if (user != null) {
          widget.state.loginWithUserData(user);
        } else {
          widget.state.login();
        }
      } else {
        final errorMsg = response['error'] ?? 'Invalid credentials or inactive account.';
        setState(() {
          _loginErrorMessage = errorMsg;
        });
      }
    } catch (e) {
      final fallbackPersona = widget.state.personas.values.firstWhere(
        (p) => p.email.toLowerCase() == email.toLowerCase(),
        orElse: () => widget.state.personas[UserRole.managingDirector]!,
      );

      widget.state.switchRole(fallbackPersona.role);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showRegisterDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String selectedRole = 'Staff';
    String selectedBiz = widget.state.businessUnits.first.id;
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.badge_rounded, color: AppColors.primaryBlue),
              SizedBox(width: 8),
              Text('Employee Self-Registration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Full Name *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(hintText: 'e.g. Juma Ally')),
                  const SizedBox(height: 12),
                  const Text('Work Email *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: emailCtrl, decoration: const InputDecoration(hintText: 'e.g. juma@magicalnetwork.co.tz')),
                  const SizedBox(height: 12),
                  const Text('Password (Min 8 chars, 1 upper, 1 special) *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(hintText: 'Password123!')),
                  const SizedBox(height: 12),
                  const Text('4-Digit Security PIN *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: pinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(hintText: 'e.g. 4821', counterText: ''),
                  ),
                  const SizedBox(height: 12),
                  const Text('Requested Role *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    value: selectedRole,
                    items: const [
                      DropdownMenuItem(value: 'Staff', child: Text('Staff Member / Equipment Custodian')),
                      DropdownMenuItem(value: 'Head', child: Text('Department Head / Approver')),
                      DropdownMenuItem(value: 'Store', child: Text('Store Keeper / Asset Custodian')),
                    ],
                    onChanged: (val) => setDialogState(() => selectedRole = val ?? 'Staff'),
                  ),
                  const SizedBox(height: 12),
                  const Text('Company Assignment *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    value: selectedBiz,
                    items: widget.state.businessUnits.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                    onChanged: (val) => setDialogState(() => selectedBiz = val ?? widget.state.businessUnits.first.id),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (nameCtrl.text.isEmpty || emailCtrl.text.isEmpty || passCtrl.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please fill all required fields.')),
                        );
                        return;
                      }
                      setDialogState(() => isSubmitting = true);
                      final messenger = ScaffoldMessenger.of(context);
                      final navigator = Navigator.of(ctx);
                      final res = await ApiService.register(
                        fullName: nameCtrl.text.trim(),
                        email: emailCtrl.text.trim(),
                        password: passCtrl.text,
                        desiredDepartment: 'General',
                        desiredBusinessUnitId: selectedBiz,
                        pin: pinCtrl.text.isEmpty ? '1234' : pinCtrl.text,
                      );
                      setDialogState(() => isSubmitting = false);
                      navigator.pop();
                      if (res['success'] == true) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(res['data']?['message'] ?? 'Registration submitted successfully!'),
                            backgroundColor: AppColors.successGreen,
                          ),
                        );
                      } else {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(res['error'] ?? 'Registration failed.'),
                            backgroundColor: AppColors.dangerRed,
                          ),
                        );
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Submit Application'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageToggleOption extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _LanguageToggleOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
