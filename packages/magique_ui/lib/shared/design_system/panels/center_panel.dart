// Magique Enterprise 5-Panel Architecture: Panel 3 (Center Panel)
// Responsibility: Primary Operational Workbench, Interactive KPI Strip & Data Workspace

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';

class MagiqueCenterPanel extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final List<Widget>? kpiCards;
  final Widget child;
  final EdgeInsets? padding;
  final bool showBreadcrumbs;
  final List<String>? breadcrumbs;

  const MagiqueCenterPanel({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.kpiCards,
    required this.child,
    this.padding,
    this.showBreadcrumbs = false,
    this.breadcrumbs,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);

    final contentPadding = padding ??
        EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : (isTablet ? 18 : 24),
          vertical: isMobile ? 12 : 18,
        );

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.workspaceGradientStart,
            AppColors.workspaceGradientEnd,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Module Header Toolbar (Title & Actions)
          Padding(
            padding: EdgeInsets.fromLTRB(
              contentPadding.left,
              contentPadding.top,
              contentPadding.right,
              0,
            ),
            child: _buildHeaderToolbar(context, isMobile),
          ),

          // 2. Interactive KPI Metric Strip (if provided)
          if (kpiCards != null && kpiCards!.isNotEmpty) ...[
            const SizedBox(height: 14),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: contentPadding.left),
              child: _buildResponsiveKpiStrip(context, isMobile, isTablet),
            ),
          ],

          const SizedBox(height: 14),

          // 3. Master Workspace Stage
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                contentPadding.left,
                0,
                contentPadding.right,
                contentPadding.bottom,
              ),
              child: child,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderToolbar(BuildContext context, bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (actions != null && actions!.isNotEmpty) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: actions!
                    .map((a) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: a,
                        ))
                    .toList(),
              ),
            ),
          ],
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Left Title & Breadcrumbs
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showBreadcrumbs && breadcrumbs != null && breadcrumbs!.isNotEmpty) ...[
                Row(
                  children: [
                    for (int i = 0; i < breadcrumbs!.length; i++) ...[
                      Text(
                        breadcrumbs![i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: i == breadcrumbs!.length - 1 ? FontWeight.w700 : FontWeight.w500,
                          color: i == breadcrumbs!.length - 1 ? AppColors.primaryBlue : AppColors.textMuted,
                        ),
                      ),
                      if (i < breadcrumbs!.length - 1)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.chevron_right_rounded, size: 14, color: AppColors.textMuted),
                        ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
              ],
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Right Action Toolbar Buttons
        if (actions != null && actions!.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: actions!
                .map((a) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: a,
                    ))
                .toList(),
          ),
      ],
    );
  }

  Widget _buildResponsiveKpiStrip(BuildContext context, bool isMobile, bool isTablet) {
    final cards = kpiCards!;

    // A. Small Screens: Horizontal swipeable carousel
    if (isMobile) {
      return SizedBox(
        height: 88,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: cards.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (ctx, index) {
            return SizedBox(
              width: 170,
              child: cards[index],
            );
          },
        ),
      );
    }

    // B. Medium Screens (Tablet): 2x2 grid
    if (isTablet) {
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: cards.map((card) {
          return LayoutBuilder(builder: (ctx, constraints) {
            // Half width minus spacing
            final width = (MediaQuery.sizeOf(ctx).width - 68 - 36 - 10) / 2;
            return SizedBox(
              width: width.clamp(180.0, 360.0),
              child: card,
            );
          });
        }).toList(),
      );
    }

    // C. Big Screens (Desktop): Single row of 4 columns
    return Row(
      children: cards
          .map((card) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: card,
                ),
              ))
          .toList(),
    );
  }
}
