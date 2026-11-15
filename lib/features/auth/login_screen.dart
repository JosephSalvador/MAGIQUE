import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    if (isMobile) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: SingleChildScrollView(
          child: Column(
            children: [
              _buildHeroPanel(isCompact: true),
              Padding(
                padding: const EdgeInsets.all(24),
                child: _buildLoginForm(),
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
            child: _buildHeroPanel(isCompact: false),
          ),
          Expanded(
            flex: 6,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: _buildLoginForm(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroPanel({required bool isCompact}) {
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
                child: const Text(
                  'SECURE ENTERPRISE CONTROL',
                  style: TextStyle(
                    color: AppColors.cyanAccent,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -0.8,
                  ),
                  children: [
                    TextSpan(text: 'One system.\nEvery operation.\n'),
                    TextSpan(
                      text: 'Fully accountable.',
                      style: TextStyle(color: AppColors.tealAccent),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Assets, bar stock, invoicing, and audit controls—connected in one secure workspace.',
                style: TextStyle(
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
            child: const Row(
              children: [
                Icon(Icons.shield_outlined, color: AppColors.cyanAccent, size: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Role-protected access',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Every action is identified, timestamped, and permanently auditable.',
                        style: TextStyle(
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

  Widget _buildLoginForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'WELCOME BACK',
          style: TextStyle(
            color: AppColors.primaryBlue,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Sign in to your workspace',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Use your company credentials to continue.',
          style: TextStyle(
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
        const Text(
          'Company Email *',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            hintText: 'e.g. amara@magicalnetwork.co.tz',
            prefixIcon: Icon(Icons.mail_outline_rounded, size: 18),
          ),
        ),
        const SizedBox(height: 18),

        // Password Field
        const Text(
          'Password *',
          style: TextStyle(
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
            hintText: 'Enter your account password',
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
            suffixIcon: TextButton(
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
              child: Text(
                _obscurePassword ? 'Show' : 'Hide',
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
                const Text(
                  'Keep me signed in',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Contact your System Administrator or IT Helpdesk (Masaki HQ) to reset credentials.'),
                  ),
                );
              },
              child: const Text(
                'Forgot password?',
                style: TextStyle(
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
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_rounded, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Sign in to Workspace',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),

        // Staff Self-Registration Button (Persisted to PostgreSQL API)
        OutlinedButton.icon(
          onPressed: () => _showRegisterDialog(context),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
          label: const Text('Staff Self-Registration'),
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
              const Row(
                children: [
                  Icon(Icons.key_outlined, size: 14, color: AppColors.primaryBlue),
                  SizedBox(width: 6),
                  Text('AUTHORIZED COMPANY DOMAIN ACCOUNTS (PASSWORD: Password123!)',
                      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.6)),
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
        const Center(
          child: Text(
            'Enterprise IAM: Passwords require 8+ chars, upper, lower, number & symbol.',
            style: TextStyle(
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
        ),
      ),
    );
  }

  Future<void> _handleRealLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => _loginErrorMessage = 'Please enter both your work email and password.');
      return;
    }

    setState(() {
      _isLoading = true;
      _loginErrorMessage = null;
    });

    try {
      final res = await ApiService.login(email: email, password: password);
      if (res['success'] == true) {
        final data = res['data'];
        final user = data['user'] ?? data;
        widget.state.loginWithUserData(user);
      } else {
        setState(() => _loginErrorMessage = res['error'] ?? 'Invalid email or password.');
      }
    } catch (e) {
      setState(() => _loginErrorMessage = 'Authentication error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showRegisterDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final deptCtrl = TextEditingController(text: 'Production & Media');
    final passwordCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String selectedBuId = widget.state.businessUnits.first.id;
    String? errorMessage;
    bool isRegistering = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.badge_outlined, color: AppColors.primaryBlue, size: 22),
                  SizedBox(width: 10),
                  Text('Staff Self-Registration', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Registers a staff applicant in the Zero-Trust holding queue. Access remains at 0 modules until verified by an Administrator.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                      ),
                      const SizedBox(height: 16),
                      if (errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.dangerBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.dangerRed.withOpacity(0.3)),
                          ),
                          child: Text(
                            errorMessage!,
                            style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name *',
                          hintText: 'e.g. Salva Kelvin',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: emailCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Work Email *',
                          hintText: 'e.g. salva@magicalnetwork.co.tz',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: selectedBuId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Target Subsidiary *'),
                        items: widget.state.businessUnits.map((b) {
                          return DropdownMenuItem(value: b.id, child: Text(b.name, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedBuId = val);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: deptCtrl,
                        decoration: const InputDecoration(labelText: 'Desired Department *'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: passwordCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password (8+ chars, upper, lower, number, symbol) *',
                          hintText: 'e.g. Str0ng#Pass2026',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: pinCtrl,
                        maxLength: 4,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '4-Digit Handshake PIN (Non-trivial) *',
                          hintText: 'e.g. 7492 (No 1234 or 0000)',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isRegistering
                      ? null
                      : () async {
                          final name = nameCtrl.text.trim();
                          final email = emailCtrl.text.trim();
                          final pass = passwordCtrl.text;
                          final pin = pinCtrl.text.trim();

                          if (name.isEmpty || email.isEmpty) {
                            setDialogState(() => errorMessage = 'Name and email are required.');
                            return;
                          }
                          if (pass.length < 8 ||
                              !pass.contains(RegExp(r'[A-Z]')) ||
                              !pass.contains(RegExp(r'[a-z]')) ||
                              !pass.contains(RegExp(r'[0-9]')) ||
                              !pass.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) {
                            setDialogState(() => errorMessage =
                                'Password must be 8+ chars and contain upper, lower, digit, and symbol.');
                            return;
                          }
                          if (pin.length != 4 ||
                              !pin.contains(RegExp(r'^[0-9]{4}$')) ||
                              pin == '0000' ||
                              pin == '1234' ||
                              pin == '1111') {
                            setDialogState(() => errorMessage =
                                'PIN must be 4 non-trivial digits (e.g. not 1234 or 0000).');
                            return;
                          }

                          setDialogState(() {
                            isRegistering = true;
                            errorMessage = null;
                          });

                          final bu = widget.state.businessUnits.firstWhere((b) => b.id == selectedBuId);

                          // 1. Post to real PostgreSQL backend API
                          final res = await ApiService.register(
                            fullName: name,
                            email: email,
                            desiredDepartment: deptCtrl.text.trim(),
                            desiredBusinessUnitId: bu.id,
                            password: pass,
                            pin: pin,
                          );

                          if (res['success'] == true) {
                            // 2. Put user into pending applicant holding state
                            widget.state.registerStaff(
                              fullName: name,
                              email: email,
                              department: deptCtrl.text.trim(),
                              businessUnitId: bu.id,
                              businessUnitName: bu.name,
                              officeLocation: bu.officeLocation,
                            );

                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                            }
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text('Applicant $name successfully registered to PostgreSQL database!'),
                                  backgroundColor: AppColors.successGreen,
                                ),
                              );
                            }
                          } else {
                            setDialogState(() {
                              isRegistering = false;
                              errorMessage = res['error'] ?? 'Registration failed.';
                            });
                          }
                        },
                  child: isRegistering
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Submit Application'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
