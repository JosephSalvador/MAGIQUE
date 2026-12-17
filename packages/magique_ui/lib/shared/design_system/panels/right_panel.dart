// Magique Enterprise 5-Panel Architecture: Panel 4 (Right Panel)
// Responsibility: Contextual Inspector, Slide-Over Action Drawer & Mobile Bottom Sheet

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';

class MagiqueRightPanel extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? statusBadge;
  final Widget child;
  final List<Widget>? footerActions;
  final VoidCallback onClose;
  final double width;
  final bool isStickyFooter;

  const MagiqueRightPanel({
    super.key,
    required this.title,
    this.subtitle,
    this.statusBadge,
    required this.child,
    this.footerActions,
    required this.onClose,
    this.width = 460.0,
    this.isStickyFooter = true,
  });

  /// Static adaptive launcher that automatically opens as an overlay drawer on Desktop/Tablet
  /// or as a draggable modal bottom sheet on Mobile.
  static Future<T?> showAdaptive<T>({
    required BuildContext context,
    required String title,
    String? subtitle,
    Widget? statusBadge,
    required Widget child,
    List<Widget>? footerActions,
    double width = 480.0,
  }) {
    if (Responsive.isMobile(context)) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => _MobileBottomSheetContainer(
          title: title,
          subtitle: subtitle,
          statusBadge: statusBadge,
          footerActions: footerActions,
          child: child,
        ),
      );
    }

    // On Desktop & Tablet: Display in slide-over dialog/drawer
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss Inspector',
      barrierColor: Colors.black.withOpacity(0.35),
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (ctx, anim1, anim2) {
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: Colors.transparent,
            child: SizedBox(
              width: width.clamp(360.0, MediaQuery.sizeOf(ctx).width * 0.9),
              height: double.infinity,
              child: MagiqueRightPanel(
                title: title,
                subtitle: subtitle,
                statusBadge: statusBadge,
                footerActions: footerActions,
                onClose: () => Navigator.of(ctx).pop(),
                child: child,
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, widget) {
        final curved = CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: widget,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: AppColors.borderLight, width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 20,
            offset: Offset(-4, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Header Bar
          _buildHeader(context),

          const Divider(height: 1, thickness: 1, color: AppColors.borderLight),

          // 2. Scrollable Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              child: child,
            ),
          ),

          // 3. Sticky Action Footer
          if (footerActions != null && footerActions!.isNotEmpty) ...[
            const Divider(height: 1, thickness: 1, color: AppColors.borderLight),
            _buildFooter(context),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      color: Colors.white,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (statusBadge != null) ...[
                      const SizedBox(width: 8),
                      statusBadge!,
                    ],
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textSecondary),
            tooltip: 'Close (Esc)',
            onPressed: onClose,
            splashRadius: 18,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      color: AppColors.subtleSurface,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: footerActions!
            .map((action) => Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: action,
                ))
            .toList(),
      ),
    );
  }
}

/// Mobile Draggable Modal Bottom Sheet representation of Panel 4
class _MobileBottomSheetContainer extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? statusBadge;
  final Widget child;
  final List<Widget>? footerActions;

  const _MobileBottomSheetContainer({
    required this.title,
    this.subtitle,
    this.statusBadge,
    required this.child,
    this.footerActions,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.45,
        maxChildSize: 0.95,
        builder: (ctx, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x28000000),
                  blurRadius: 24,
                  offset: Offset(0, -6),
                ),
              ],
            ),
            child: Column(
              children: [
                // Drag Handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderMedium,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Sheet Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (statusBadge != null) ...[
                                  const SizedBox(width: 8),
                                  statusBadge!,
                                ],
                              ],
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, thickness: 1, color: AppColors.borderLight),

                // Scrollable Sheet Content
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(18),
                    child: child,
                  ),
                ),

                // Sticky Sheet Footer (Overflow-Safe on Small Phones)
                if (footerActions != null && footerActions!.isNotEmpty) ...[
                  const Divider(height: 1, thickness: 1, color: AppColors.borderLight),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    color: AppColors.subtleSurface,
                    child: SafeArea(
                      top: false,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: footerActions!
                                .map((a) => Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: a,
                                    ))
                                .toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
