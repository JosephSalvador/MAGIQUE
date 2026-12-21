import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_ui/shared/widgets/workstation_terminal_dialog.dart';
import '../../shared/widgets/mobile_downloads_dialog.dart';

/// Portal sign-in screen: strictly Employee Code + 4-digit PIN (no email/password or SSO).
class LoginScreen extends StatefulWidget {
  final AppState state;

  const LoginScreen({super.key, required this.state});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  bool _obscurePin = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  String _normalizeEmployeeCode(String raw) {
    final trimmed = raw.trim().toUpperCase();
    if (trimmed.isEmpty) return '';
    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      return trimmed.length < 3 ? 'EMP-${trimmed.padLeft(3, '0')}' : 'EMP-$trimmed';
    }
    return trimmed;
  }

  Future<void> _handleCodePinLogin() async {
    final sw = widget.state.isSwahili;
    final code = _normalizeEmployeeCode(_codeController.text);
    final pin = _pinController.text.trim();

    if (code.isEmpty) {
      setState(() => _errorMessage = sw ? 'Weka namba yako ya mfanyakazi (mf. EMP-1001 au OWNER-001).' : 'Enter your employee code (e.g. EMP-1001 or OWNER-001).');
      return;
    }
    if (pin.length != 4 || !RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _errorMessage = sw ? 'Weka PIN ya tarakimu 4.' : 'Enter your 4-digit PIN.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiService.terminalPinLogin(
        employeeCodeOrEmail: code,
        pin: pin,
        terminalCode: 'WEB-PORTAL',
      );
      if (!mounted) return;
      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>?;
        final user = data?['user'] as Map<String, dynamic>?;
        if (user != null) {
          _pinController.clear();
          widget.state.loginWithUserData(user);
          return;
        }
      }
      setState(() => _errorMessage = res['error']?.toString() ?? (sw ? 'Namba au PIN si sahihi.' : 'Invalid employee code or PIN.'));
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = sw ? 'Tatizo la mtandao. Jaribu tena.' : 'Network error. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildLanguagePill() {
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
            return _buildAdaptiveMobileView(constraints, s);
          }
          return _buildDesktopSplitView(constraints, s);
        },
      ),
    );
  }

  Widget _buildAdaptiveMobileView(BoxConstraints constraints, AppStrings s) {
    final isMobile = constraints.maxWidth < 600;
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9), Color(0xFFE2E8F0)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 18 : 32, vertical: isMobile ? 20 : 36),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const MagiqueLogoBadge(size: 38, isDark: false),
                      _buildLanguagePill(),
                    ],
                  ),
                  SizedBox(height: isMobile ? 18 : 28),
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
                    child: _buildCodePinForm(s),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    '© 2026 Magique Business OS',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopSplitView(BoxConstraints constraints, AppStrings s) {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(child: _buildHeroPanel(s)),
            ),
          ),
        ),
        Expanded(
          flex: 6,
          child: Stack(
            children: [
              Positioned(top: 24, right: 28, child: _buildLanguagePill()),
              Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: constraints.maxWidth >= 1200 ? 56 : 36, vertical: 36),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildCodePinForm(s),
                        const SizedBox(height: 24),
                        const Text(
                          '© 2026 Magique Business OS',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroPanel(AppStrings s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 48),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.heroGradientStart, AppColors.heroGradientMid, AppColors.heroGradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const MagiqueLogoBadge(size: 46, isDark: true),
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
                    Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.cyanAccent, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(
                      s.loginBadge,
                      style: const TextStyle(color: AppColors.cyanAccent, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white, height: 1.15, letterSpacing: -0.9),
                  children: [
                    TextSpan(text: s.loginHeroLine1),
                    TextSpan(text: s.loginHeroLine2, style: const TextStyle(color: AppColors.cyanAccent)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(s.loginHeroSubtitle, style: const TextStyle(color: AppColors.sidebarTextMuted, fontSize: 14.5, height: 1.5)),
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
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.successGreen, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              const Text('Magique OS', style: TextStyle(color: AppColors.sidebarTextMuted, fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 0.4)),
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
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildCodePinForm(AppStrings s) {
    final sw = widget.state.isSwahili;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          sw ? 'INGIA KWA NAMBA NA PIN' : 'CODE & PIN SIGN-IN',
          style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Text(
          s.loginTitle,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6),
        ),
        const SizedBox(height: 6),
        Text(
          sw
              ? 'Tumia Namba yako ya Mfanyakazi na PIN ya tarakimu 4 pekee.'
              : 'Sign in using your Employee Code and 4-digit PIN only.',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 22),

        // Employee Code field
        Text(
          sw ? 'Namba ya Mfanyakazi' : 'Employee Code',
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _codeController,
          textCapitalization: TextCapitalization.characters,
          enabled: !_isLoading,
          decoration: InputDecoration(
            hintText: sw ? 'mf. EMP-1001 au OWNER-001' : 'e.g. EMP-1001 or OWNER-001',
            prefixIcon: const Icon(Icons.badge_outlined, size: 19, color: AppColors.textMuted),
            filled: true,
            fillColor: AppColors.subtleSurface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.borderLight)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.borderLight)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),

        const SizedBox(height: 16),

        // 4-Digit PIN field
        Text(
          sw ? 'PIN ya Tarakimu 4' : '4-Digit PIN',
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _pinController,
          obscureText: _obscurePin,
          enabled: !_isLoading,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
          onSubmitted: (_) => _handleCodePinLogin(),
          style: const TextStyle(fontSize: 18, letterSpacing: 8, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            hintText: '••••',
            hintStyle: const TextStyle(letterSpacing: 6),
            prefixIcon: const Icon(Icons.pin_outlined, size: 19, color: AppColors.textMuted),
            suffixIcon: IconButton(
              icon: Icon(_obscurePin ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 19, color: AppColors.textMuted),
              onPressed: () => setState(() => _obscurePin = !_obscurePin),
            ),
            filled: true,
            fillColor: AppColors.subtleSurface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.borderLight)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.borderLight)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),

        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.dangerRed),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_errorMessage!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 20),

        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : _handleCodePinLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: _isLoading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.login_rounded, size: 19),
            label: Text(
              sw ? 'Ingia Portal' : 'Sign In to Portal',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),

        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: _isLoading ? null : () => WorkstationTerminalDialog.show(context: context, state: widget.state),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            side: const BorderSide(color: AppColors.borderLight, width: 1.2),
            foregroundColor: AppColors.textPrimary,
          ),
          icon: const Icon(Icons.dialpad_rounded, size: 18),
          label: Text(
            sw ? 'Fungua Kibodi ya PIN' : 'Open Touch PIN Keypad',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ),

        const SizedBox(height: 16),

        Center(
          child: TextButton.icon(
            onPressed: () => MobileDownloadsDialog.show(context, isSwahili: sw),
            icon: const Icon(Icons.install_mobile_rounded, size: 17, color: AppColors.primaryBlue),
            label: Text(
              sw ? 'Pakua App ya POS / Simu' : 'Download POS / Mobile Apps',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
            ),
          ),
        ),
      ],
    );
  }
}

class _LanguageToggleOption extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _LanguageToggleOption({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isSelected
              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 4, offset: const Offset(0, 1))]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? AppColors.primaryBlue : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}
