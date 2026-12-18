import 'package:flutter/material.dart';
import '../../shared/widgets/mobile_downloads_dialog.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/google_sso_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_ui/shared/widgets/workstation_terminal_dialog.dart';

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
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _showPasswordForm = false;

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

    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 960) {
            return _buildAdaptiveMobileView(
              context: context,
              constraints: constraints,
              s: s,
            );
          }

          return _buildDesktopSplitView(
            context: context,
            constraints: constraints,
            s: s,
          );
        },
      ),
    );
  }

  /// Mobile & Tablet Unified Adaptive Canvas (< 960px)
  /// Eliminates the disjointed two-tone stacked layout.
  /// Seamless, centered, elevated enterprise card with zero awkward contrast breaks.
  Widget _buildAdaptiveMobileView({
    required BuildContext context,
    required BoxConstraints constraints,
    required AppStrings s,
  }) {
    final isMobile = constraints.maxWidth < 600;
    final isSwahili = widget.state.isSwahili;

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFF8FAFC),
            Color(0xFFF1F5F9),
            Color(0xFFE2E8F0),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 18 : 32,
              vertical: isMobile ? 20 : 36,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Sleek Top Header Bar: Logo + Language Toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const MagiqueLogoBadge(size: 38, isDark: false),
                      _buildLanguagePill(s),
                    ],
                  ),

                  SizedBox(height: isMobile ? 18 : 28),

                  // Floating Elevated Card (The Masterpiece)
                  Container(
                    padding: EdgeInsets.all(isMobile ? 22 : 36),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.borderLight, width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Enterprise Status Badge
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.15)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryBlue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    s.loginBadge,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.primaryBlue,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Title
                        Text(
                          s.loginTitle,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: isMobile ? 23 : 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),

                        const SizedBox(height: 20),

                        // 1. PRIMARY: Fast 4-Digit Workstation PIN
                        _buildTerminalPinButton(s),

                        const SizedBox(height: 12),

                        // 2. SECONDARY: Continue with Google
                        _buildGoogleButton(s),

                        const SizedBox(height: 16),

                        // 3. COLLAPSED PASSWORD FORM
                        _buildEmergencyPasswordToggle(s, isSwahili),

                        if (_showPasswordForm) ...[
                          const SizedBox(height: 12),
                          _buildEmergencyPasswordForm(s),
                        ],

                        const SizedBox(height: 14),

                        _buildMobileAppsDownloadTrigger(isSwahili),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Bottom Enterprise Footer
                  const Text(
                    '© 2026 Magique Business OS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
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

  /// Desktop Two-Column Split Screen View (>= 960px)
  /// Left 45%: Immersive Brand Experience with Midnight Sapphire Gradient
  /// Right 55%: Ultra-clean interactive login canvas
  Widget _buildDesktopSplitView({
    required BuildContext context,
    required BoxConstraints constraints,
    required AppStrings s,
  }) {
    return Row(
      children: [
        // Left 45%: Brand Experience Hero Panel
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: _buildHeroPanel(s: s),
              ),
            ),
          ),
        ),

        // Right 55%: Interactive Login Canvas
        Expanded(
          flex: 6,
          child: Stack(
            children: [
              // Language Pill at Top-Right
              Positioned(
                top: 24,
                right: 28,
                child: _buildLanguagePill(s),
              ),

              // Centered Form
              Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: constraints.maxWidth >= 1200 ? 56 : 36,
                    vertical: 36,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: _buildDesktopLoginForm(s: s),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroPanel({required AppStrings s}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 48),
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Crisp Modern Vector Logo Badge
          const MagiqueLogoBadge(size: 46, isDark: true),

          // Core Enterprise Messaging
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.cyanAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      s.loginBadge,
                      style: const TextStyle(
                        color: AppColors.cyanAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.15,
                    letterSpacing: -0.9,
                  ),
                  children: [
                    TextSpan(text: s.loginHeroLine1),
                    TextSpan(
                      text: s.loginHeroLine2,
                      style: const TextStyle(color: AppColors.cyanAccent),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                s.loginHeroSubtitle,
                style: const TextStyle(
                  color: AppColors.sidebarTextMuted,
                  fontSize: 14.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _buildHeroChip(Icons.dialpad_rounded, s.fourDigitPin),
                  _buildHeroChip(Icons.inventory_2_outlined, s.menuAssetManagement),
                  _buildHeroChip(Icons.local_bar_outlined, s.menuBarStock),
                  _buildHeroChip(Icons.receipt_long_outlined, s.menuInvoices),
                ],
              ),
            ],
          ),

          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.successGreen,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Magique OS',
                style: TextStyle(
                  color: AppColors.sidebarTextMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.cyanAccent),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopLoginForm({required AppStrings s}) {
    final isSwahili = widget.state.isSwahili;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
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
        const SizedBox(height: 8),
        Text(
          s.loginTitle,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 24),

        // 1. PRIMARY: Fast 4-Digit PIN
        _buildTerminalPinButton(s),

        const SizedBox(height: 12),

        // 2. SECONDARY: Continue with Google
        _buildGoogleButton(s),

        const SizedBox(height: 20),

        // 3. COLLAPSED PASSWORD FORM
        _buildEmergencyPasswordToggle(s, isSwahili),

        if (_showPasswordForm) ...[
          const SizedBox(height: 12),
          _buildEmergencyPasswordForm(s),
        ],

        const SizedBox(height: 16),

        _buildMobileAppsDownloadTrigger(isSwahili),

        const SizedBox(height: 24),

        const Text(
          '© 2026 Magique Business OS',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            color: AppColors.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildGoogleButton(AppStrings s) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isLoading ? null : _handleGoogleSignInPrompt,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderLight, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: _isLoading && _isGoogleLoading
              ? const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildGoogleGLogo(),
                    const SizedBox(width: 14),
                    Flexible(
                      child: Text(
                        s.loginGoogleBtn,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildTerminalPinButton(AppStrings s) {
    return ElevatedButton(
      onPressed: _isLoading ? null : () => WorkstationTerminalDialog.show(context: context, state: widget.state),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.dialpad_rounded, size: 19),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              s.loginTerminalBtn,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmergencyPasswordToggle(AppStrings s, bool isSwahili) {
    return Center(
      child: TextButton.icon(
        onPressed: () {
          setState(() => _showPasswordForm = !_showPasswordForm);
        },
        icon: Icon(
          _showPasswordForm ? Icons.keyboard_arrow_up_rounded : Icons.lock_outline_rounded,
          size: 15,
          color: AppColors.textMuted,
        ),
        label: Text(
          _showPasswordForm ? s.loginHide : s.usePassword,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildEmergencyPasswordForm(AppStrings s) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.loginEmailLabel,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              hintText: s.loginEmailHint,
              prefixIcon: const Icon(Icons.mail_outline_rounded, size: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            s.loginPasswordLabel,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              hintText: s.loginPasswordHint,
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 16),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _isLoading ? null : _handleRealLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: _isLoading && !_isGoogleLoading
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(s.loginBtnSubmit),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleGLogo() {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(shape: BoxShape.circle),
      child: Center(
        child: Text(
          'G',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Colors.blue.shade700,
          ),
        ),
      ),
    );
  }

  /// Google Enterprise Single Sign-On prompt (100% unpinned, real OIDC / OAuth 2.0 with fallback)
  Future<void> _handleGoogleSignInPrompt() async {
    final isSwahili = widget.state.isSwahili;

    setState(() {
      _isGoogleLoading = true;
    });

    // 1. Attempt Official Google Identity Services (OIDC / OAuth 2.0 Web Prompt)
    String? googleIdToken;
    try {
      googleIdToken = await GoogleSsoService.requestGoogleIdToken(ApiService.googleClientId);
    } catch (_) {
      googleIdToken = null;
    }

    if (!mounted) return;

    if (googleIdToken != null && googleIdToken.isNotEmpty) {
      // Authenticated with cryptographic Google proof!
      await _processGoogleSso(idToken: googleIdToken);
      return;
    }

    setState(() {
      _isGoogleLoading = false;
    });

    // 2. Fallback dialog if Google GIS popup was closed, suppressed, or in test environment
    final emailCtrl = TextEditingController();
    final s = AppStrings.of(widget.state.currentLanguage);

    final selectedEmail = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildGoogleGLogo(),
                    const SizedBox(width: 10),
                    Text(
                      s.loginGoogleBtn,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(color: AppColors.borderLight, height: 1),
                const SizedBox(height: 16),

                Text(
                  s.loginEmailLabel,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: emailCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: s.loginEmailHint,
                    prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 18),

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(s.cancelLabel),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final email = emailCtrl.text.trim();
                        if (email.isNotEmpty) {
                          Navigator.pop(ctx, email);
                        } else {
                          AppToast.warning(
                            ctx,
                            isSwahili ? 'Weka barua pepe' : 'Enter email',
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(s.confirmLabel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (selectedEmail != null && selectedEmail.isNotEmpty) {
      await _processGoogleSso(email: selectedEmail);
    }
  }

  Future<void> _processGoogleSso({String? email, String? idToken}) async {
    setState(() {
      _isLoading = true;
      _isGoogleLoading = true;
    });

    try {
      final res = await ApiService.googleSsoLogin(
        email: email,
        idToken: idToken,
        deviceName: 'Magique Workstation Client',
      );

      if (!mounted) return;

      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        final requiresPinSetup = res['requiresPinSetup'] == true;

        if (user != null) {
          final isSw = widget.state.isSwahili;
          final acctStatus = (user['accountStatusName'] ?? user['accountStatus'] ?? '').toString().toLowerCase();
          final isPending = acctStatus == 'pendingactivation' || acctStatus == '0';
          if (isPending) {
            widget.state.loginWithUserData(user);
            AppToast.info(
              context,
              isSw
                  ? 'Ombi lako limetumwa kwa Admin kwa uthibitisho.'
                  : 'Access request sent — waiting for Admin approval.',
            );
          } else if (requiresPinSetup) {
            final pinEnrolled = await _showInitialPinSetupModal(user['fullName']?.toString() ?? 'Staff');
            if (pinEnrolled == true && mounted) {
              // Mark PIN as already enrolled so MainShell does NOT pop up a second Weka PIN modal
              final updatedUser = <String, dynamic>{
                ...user,
                'hasPin': true,
                'pinResetDue': false,
              };
              widget.state.loginWithUserData(updatedUser);
              widget.state.markPinSetupComplete();
              AppToast.success(
                context,
                isSw
                    ? 'Karibu kwenye mfumo, ${user['fullName'] ?? 'SuperAdmin'}!'
                    : 'Welcome, ${user['fullName'] ?? 'SuperAdmin'}!',
              );
            }
          } else if (mounted) {
            widget.state.loginWithUserData(user);
            AppToast.success(
              context,
              isSw
                  ? 'Karibu kwenye mfumo, ${user['fullName'] ?? 'SuperAdmin'}!'
                  : 'Welcome, ${user['fullName'] ?? 'SuperAdmin'}!',
            );
          }
        }
      } else if (mounted && res['canRequestAccess'] == true) {
        final isSw = widget.state.isSwahili;
        final gEmail = res['googleEmail']?.toString() ?? email ?? '';
        final gName = res['googleName']?.toString() ?? gEmail.split('@').first;
        final noteCtrl = TextEditingController();
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(isSw ? 'Omba Ruhusa ya Kuingia' : 'Request Staff Access'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSw
                      ? 'Akaunti yako ya Google haijasajiliwa bado. Bonyeza hapa chini kutuma ombi kwa Admin mara moja.'
                      : 'Your Google account is not registered yet. Tap below to send an instant access request to Admin.',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(gName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text(gEmail, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: InputDecoration(
                    labelText: isSw ? 'Namba ya Simu / Eneo (Hiari)' : 'Phone / Venue Note (Optional)',
                    hintText: isSw ? 'mf. 0712... - Bar ya Masaki' : 'e.g. 0712... - Masaki Bar',
                    isDense: true,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(isSw ? 'Ghairi' : 'Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.send_rounded, size: 16),
                label: Text(isSw ? 'Tuma Ombi' : 'Request Access'),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted) {
          final reqRes = await ApiService.googleSsoLogin(
            email: email ?? gEmail,
            idToken: idToken,
            deviceName: 'Magique Workstation Client',
            requestAccessIfUnregistered: true,
            phoneOrNote: noteCtrl.text.trim(),
            fullName: gName,
          );
          if (!mounted) return;
          if (reqRes['success'] == true && reqRes['data'] is Map<String, dynamic>) {
            final reqUser = (reqRes['data'] as Map<String, dynamic>)['user'] as Map<String, dynamic>?;
            if (reqUser != null) {
              widget.state.loginWithUserData(reqUser);
              AppToast.success(
                context,
                isSw ? 'Ombi limetumwa! Subiri Admin akubali.' : 'Request sent! Waiting for Admin approval.',
              );
            }
          } else {
            AppToast.error(
              context,
              reqRes['error']?.toString() ?? (isSw ? 'Imeshindwa kutuma ombi.' : 'Failed to send request.'),
            );
          }
        }
      } else if (mounted) {
        final isSw = widget.state.isSwahili;
        AppToast.error(
          context,
          res['error']?.toString() ??
              (isSw
                  ? 'Akaunti ya Google haijasajiliwa au haina ruhusa.'
                  : 'Google account is not registered or authorized.'),
          title: isSw ? 'Kuingia Kumeshindwa' : 'Google Sign-In Failed',
        );
      }
    } catch (_) {
      if (mounted) {
        final isSw = widget.state.isSwahili;
        AppToast.error(
          context,
          isSw
              ? 'Huduma ya uthibitisho haipatikani. Tafadhali hakikisha backend inafanya kazi.'
              : 'Authentication service is unavailable. Please ensure the backend is running.',
          title: isSw ? 'Hitilafu ya Muunganisho' : 'Connection Error',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isGoogleLoading = false;
        });
      }
    }
  }

  Future<bool?> _showInitialPinSetupModal(String staffName) {
    final pinCtrl = TextEditingController();
    final s = AppStrings.of(widget.state.currentLanguage);
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          s.loginSetPinTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.loginSetPinSubtitle,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: pinCtrl,
              autofocus: true,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: s.fourDigitPin,
                counterText: '',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              final pin = pinCtrl.text.trim();
              if (pin.length != 4) return;
              final res = await ApiService.setInitialPin(pin: pin);
              if (ctx.mounted) {
                Navigator.of(ctx).pop(res['success'] == true);
              }
            },
            child: Text(s.saveLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _handleRealLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      AppToast.warning(
        context,
        widget.state.isSwahili ? 'Tafadhali ingiza barua pepe na nenosiri.' : 'Please enter both email and password.',
        title: widget.state.isSwahili ? 'Taarifa Zinahitajika' : 'Missing Information',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await ApiService.login(email: email, password: password);

      if (!mounted) return;

      if (response['success'] == true) {
        final data = response['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        if (user != null) {
          final isSw = widget.state.isSwahili;
          widget.state.loginWithUserData(user);
          AppToast.success(
            context,
            isSw
                ? 'Karibu tena, ${user['fullName'] ?? 'Admin'}!'
                : 'Welcome back, ${user['fullName'] ?? 'Admin'}!',
            title: isSw ? 'Imekamilika' : 'Signed In',
          );
        } else {
          final isSw = widget.state.isSwahili;
          AppToast.error(
            context,
            isSw ? 'Jibu kutoka kwa server halijakamilika.' : 'Incomplete response from server.',
            title: isSw ? 'Hitilafu ya Server' : 'Server Error',
          );
        }
      } else {
        final isSw = widget.state.isSwahili;
        AppToast.error(
          context,
          response['error']?.toString() ??
              (isSw ? 'Barua pepe au nenosiri siyo sahihi.' : 'Invalid email or password.'),
          title: isSw ? 'Kuingia Kumeshindwa' : 'Authentication Failed',
        );
      }
    } catch (_) {
      if (mounted) {
        final isSw = widget.state.isSwahili;
        AppToast.error(
          context,
          isSw
              ? 'Server haipatikani kwa sasa. Hakikisha backend inafanya kazi.'
              : 'Server is currently unreachable. Please ensure the backend is running.',
          title: isSw ? 'Hitilafu ya Mtandao' : 'Network Error',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildMobileAppsDownloadTrigger(bool isSwahili) {
    return Material(
      color: AppColors.primaryBlue.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => MobileDownloadsDialog.show(context, isSwahili: isSwahili),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.18)),
          ),
          child: Row(
            children: [
              const Icon(Icons.devices_rounded, size: 19, color: AppColors.primaryBlue),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSwahili ? 'Programu za Simu' : 'Mobile Apps',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Text(
                      'iPhone · Android · Windows',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.qr_code_2_rounded, size: 19, color: AppColors.primaryBlue),
            ],
          ),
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
      child: Container(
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
