import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';

class TopHeaderBar extends StatelessWidget {
  final AppState state;
  final VoidCallback? onOpenDrawer;

  const TopHeaderBar({
    super.key,
    required this.state,
    this.onOpenDrawer,
  });

  @override
  Widget build(BuildContext context) {
    final persona = state.currentPersona;
    final isMobile = Responsive.isMobile(context);

    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 20),
      decoration: const BoxDecoration(
        color: AppColors.cardSurface,
        border: Border(
          bottom: BorderSide(color: AppColors.borderLight, width: 1),
        ),
      ),
      child: Row(
        children: [
          if (onOpenDrawer != null) ...[
            IconButton(
              icon: const Icon(Icons.menu_rounded, color: AppColors.textPrimary),
              onPressed: onOpenDrawer,
              tooltip: 'Open Menu',
            ),
            SizedBox(width: isMobile ? 4 : 8),
          ],

          // Search Field
          Expanded(
            child: Container(
              height: 38,
              constraints: const BoxConstraints(maxWidth: 360),
              decoration: BoxDecoration(
                color: AppColors.subtleSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  const Icon(Icons.search, color: AppColors.textMuted, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      state.isSwahili ? 'Tafuta...' : 'Search...',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!isMobile)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: const Text(
                        '⌘ K',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          SizedBox(width: isMobile ? 6 : 12),

          // Company Scope Selector (All Companies Holding vs Specific Subsidiary + Register)
          _CompanyScopeDropdown(state: state),

          SizedBox(width: isMobile ? 6 : 12),

          // Bilingual Language Switcher (EN | SW)
          Container(
            height: 32,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LanguageToggleOption(
                  label: 'EN',
                  title: 'English',
                  isSelected: state.currentLanguage == AppLanguage.english,
                  onTap: () => state.setLanguage(AppLanguage.english),
                ),
                _LanguageToggleOption(
                  label: 'SW',
                  title: 'Kiswahili',
                  isSelected: state.currentLanguage == AppLanguage.swahili,
                  onTap: () => state.setLanguage(AppLanguage.swahili),
                ),
              ],
            ),
          ),

          if (!isMobile) ...[
            const SizedBox(width: 8),
            // Notifications
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_none_rounded, color: AppColors.textSecondary, size: 22),
                  onPressed: () {},
                  tooltip: state.isSwahili ? 'Taarifa' : 'Notifications',
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.dangerRed,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            const SizedBox(
              height: 24,
              child: VerticalDivider(color: AppColors.borderLight, width: 1),
            ),
            const SizedBox(width: 12),
          ] else ...[
            const SizedBox(width: 6),
          ],

          // User Profile Pill
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.primaryBlue.withOpacity(0.12),
                child: Text(
                  persona.initials,
                  style: const TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (!isMobile) ...[
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      persona.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      persona.title,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CompanyScopeDropdown extends StatelessWidget {
  final AppState state;
  const _CompanyScopeDropdown({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final isMobile = Responsive.isMobile(context);
    final selectedUnit = state.selectedBusinessUnitId == null
        ? null
        : state.businessUnits.cast<BusinessUnit?>().firstWhere(
            (b) => b?.id == state.selectedBusinessUnitId,
            orElse: () => null,
          );

    final String displayText = selectedUnit == null
        ? s.allCompaniesHolding
        : (isMobile ? selectedUnit.code : selectedUnit.name);

    return PopupMenuButton<String>(
      tooltip: s.selectCompanyView,
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      onSelected: (val) {
        if (val == '__REGISTER_NEW__') {
          showRegisterCompanyDialog(context, state);
        } else if (val == '__HOLDING_ALL__') {
          state.selectBusinessUnit(null);
        } else {
          state.selectBusinessUnit(val);
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          value: '__HOLDING_ALL__',
          child: Row(
            children: [
              Icon(
                Icons.account_balance_outlined,
                size: 18,
                color: state.selectedBusinessUnitId == null ? AppColors.primaryBlue : AppColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.allCompaniesHolding,
                  style: TextStyle(
                    fontWeight: state.selectedBusinessUnitId == null ? FontWeight.w800 : FontWeight.w600,
                    color: state.selectedBusinessUnitId == null ? AppColors.primaryBlue : AppColors.textPrimary,
                    fontSize: 13,
                  ),
                ),
              ),
              if (state.selectedBusinessUnitId == null)
                const Icon(Icons.check, size: 16, color: AppColors.primaryBlue),
            ],
          ),
        ),
        const PopupMenuDivider(),
        ...state.businessUnits.map((bu) {
          final isCurrent = state.selectedBusinessUnitId == bu.id;
          return PopupMenuItem<String>(
            value: bu.id,
            child: Row(
              children: [
                Icon(
                  Icons.business_rounded,
                  size: 18,
                  color: isCurrent ? AppColors.primaryBlue : AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        bu.name,
                        style: TextStyle(
                          fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                          color: isCurrent ? AppColors.primaryBlue : AppColors.textPrimary,
                          fontSize: 12.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${bu.code} · ${bu.officeLocation}',
                        style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (isCurrent)
                  const Icon(Icons.check, size: 16, color: AppColors.primaryBlue),
              ],
            ),
          );
        }),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__REGISTER_NEW__',
          child: Row(
            children: [
              const Icon(Icons.add_circle_outline, size: 18, color: AppColors.primaryBlue),
              const SizedBox(width: 10),
              Text(
                s.btnRegisterNewCompany,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryBlue,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ],
      child: isMobile
          ? Container(
              height: 34,
              width: 34,
              decoration: BoxDecoration(
                color: selectedUnit == null ? AppColors.primaryBlue.withOpacity(0.08) : AppColors.subtleSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selectedUnit == null ? AppColors.primaryBlue.withOpacity(0.3) : AppColors.borderLight,
                ),
              ),
              child: Icon(
                selectedUnit == null ? Icons.account_balance_outlined : Icons.business_rounded,
                color: selectedUnit == null ? AppColors.primaryBlue : AppColors.textSecondary,
                size: 17,
              ),
            )
          : Container(
              height: 36,
              constraints: const BoxConstraints(maxWidth: 240),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: selectedUnit == null ? AppColors.primaryBlue.withOpacity(0.08) : AppColors.subtleSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selectedUnit == null ? AppColors.primaryBlue.withOpacity(0.3) : AppColors.borderLight,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selectedUnit == null ? Icons.account_balance_outlined : Icons.business_rounded,
                    color: selectedUnit == null ? AppColors.primaryBlue : AppColors.textSecondary,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      displayText,
                      style: TextStyle(
                        color: selectedUnit == null ? AppColors.primaryBlue : AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, color: AppColors.textSecondary, size: 18),
                ],
              ),
            ),
    );
  }
}

void showRegisterCompanyDialog(BuildContext context, AppState state) {
  final s = AppStrings.of(state.currentLanguage);
  final nameCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final locCtrl = TextEditingController();
  final tinCtrl = TextEditingController();
  final vrnCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();

  showDialog(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.add_business_rounded, color: AppColors.primaryBlue, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                s.dialogNewCompanyTitle,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.dialogNewCompanySubtitle,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: s.fieldCompanyName,
                      hintText: s.hintCompanyName,
                      prefixIcon: const Icon(Icons.business_rounded, size: 18),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? (state.isSwahili ? 'Jina la kampuni linahitajika' : 'Company name is required')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: codeCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldCompanyCode,
                            hintText: s.hintCompanyCode,
                            prefixIcon: const Icon(Icons.tag_rounded, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? (state.isSwahili ? 'Kifupi kinahitajika' : 'Code is required')
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: typeCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldBusinessType,
                            hintText: s.hintBusinessType,
                            prefixIcon: const Icon(Icons.category_outlined, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? (state.isSwahili ? 'Aina inahitajika' : 'Business type is required')
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: locCtrl,
                    decoration: InputDecoration(
                      labelText: s.fieldOfficeLocation,
                      hintText: s.hintOfficeLocation,
                      prefixIcon: const Icon(Icons.location_on_outlined, size: 18),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? (state.isSwahili ? 'Mahali panahitajika' : 'Location is required')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: tinCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldTin,
                            hintText: '145-882-904',
                            prefixIcon: const Icon(Icons.receipt_long_outlined, size: 18),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: vrnCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldVrn,
                            hintText: '40-228196-A',
                            prefixIcon: const Icon(Icons.verified_outlined, size: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(state.isSwahili ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                final name = nameCtrl.text.trim();
                final code = codeCtrl.text.trim();
                final type = typeCtrl.text.trim();
                final loc = locCtrl.text.trim();
                final tin = tinCtrl.text.trim();
                final vrn = vrnCtrl.text.trim();

                state.registerBusinessUnit(
                  name: name,
                  code: code,
                  businessType: type,
                  officeLocation: loc,
                  tinNumber: tin.isEmpty ? null : tin,
                  vrnNumber: vrn.isEmpty ? null : vrn,
                );

                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      state.isSwahili
                          ? 'Kampuni ya "$name" imesajiliwa kikamilifu kwenye Magique Group!'
                          : 'Company "$name" registered successfully into Magique Group!',
                    ),
                    backgroundColor: AppColors.successGreen,
                  ),
                );
              }
            },
            icon: const Icon(Icons.check_rounded, size: 16),
            label: Text(s.btnSaveCompany),
          ),
        ],
      );
    },
  );
}

class _LanguageToggleOption extends StatelessWidget {
  final String label;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _LanguageToggleOption({
    required this.label,
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: title,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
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
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }
}
