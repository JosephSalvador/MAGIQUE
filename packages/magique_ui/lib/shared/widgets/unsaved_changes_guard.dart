import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Prompts the user before leaving/closing a screen with unsaved edits.
class MagiqueUnsavedChangesGuard extends StatelessWidget {
  final bool hasUnsavedChanges;
  final Widget child;
  final bool isSwahili;
  final VoidCallback? onConfirmedDiscard;

  const MagiqueUnsavedChangesGuard({
    super.key,
    required this.hasUnsavedChanges,
    required this.child,
    this.isSwahili = false,
    this.onConfirmedDiscard,
  });

  /// Reusable helper for explicit Cancel/Back button handlers on forms.
  static Future<bool> confirmDiscard(
    BuildContext context, {
    required bool hasUnsavedChanges,
    bool isSwahili = false,
  }) async {
    if (!hasUnsavedChanges) return true;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isSwahili ? 'Futa Mabadiliko Ambayo Hayajahifadhiwa?' : 'Discard unsaved changes?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          isSwahili
              ? 'Una taarifa ambazo bado hujazihifadhi. Ukiondoka sasa, mabadiliko hayo yatapotea.'
              : 'You have edits that have not been saved yet. Leaving now will discard them.',
          style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isSwahili ? 'Endelea Kuhariri' : 'Keep Editing'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.dangerRed,
              foregroundColor: Colors.white,
            ),
            child: Text(isSwahili ? 'Futa Mabadiliko' : 'Discard Changes'),
          ),
        ],
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldDiscard = await confirmDiscard(
          context,
          hasUnsavedChanges: hasUnsavedChanges,
          isSwahili: isSwahili,
        );
        if (!shouldDiscard || !context.mounted) return;
        if (onConfirmedDiscard != null) {
          onConfirmedDiscard!();
        } else {
          Navigator.of(context).pop(result);
        }
      },
      child: child,
    );
  }
}
