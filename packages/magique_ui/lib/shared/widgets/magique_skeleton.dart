import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';

/// Zero-dependency animated shimmer placeholder block for light and dark UI surfaces.
class MagiqueSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final bool darkMode;

  const MagiqueSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius,
    this.darkMode = false,
  });

  @override
  State<MagiqueSkeletonBox> createState() => _MagiqueSkeletonBoxState();
}

class _MagiqueSkeletonBoxState extends State<MagiqueSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.darkMode
        ? const Color(0xFF1E293B)
        : const Color(0xFFE9EDF3);
    final highlightColor = widget.darkMode
        ? const Color(0xFF334155)
        : const Color(0xFFF6F8FB);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final slide = (_controller.value * 2) - 1;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? AppRadius.radiusSm,
            gradient: LinearGradient(
              begin: Alignment(slide - 0.8, 0),
              end: Alignment(slide + 0.8, 0),
              colors: [baseColor, highlightColor, baseColor],
            ),
          ),
        );
      },
    );
  }
}

/// Enterprise data-table skeleton loader showing 6–8 shimmer rows instead of centered spinners.
class MagiqueTableSkeleton extends StatelessWidget {
  final int rows;
  final int columns;
  final bool darkMode;

  const MagiqueTableSkeleton({
    super.key,
    this.rows = 7,
    this.columns = 5,
    this.darkMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final colCount = isMobile ? 2 : columns.clamp(2, 7);

    if (isMobile) {
      return Padding(
        padding: AppSpacing.paddingBase,
        child: Column(
          children: List.generate(
            rows.clamp(1, 5),
            (i) => Container(
              margin: EdgeInsets.only(bottom: i == 4 ? 0 : AppSpacing.md),
              padding: AppSpacing.paddingBase,
              decoration: BoxDecoration(
                color: darkMode ? const Color(0xFF141820) : AppColors.cardSurface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(
                  color: darkMode ? const Color(0xFF232A38) : AppColors.borderLight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      MagiqueSkeletonBox(width: 140, height: 15, darkMode: darkMode),
                      MagiqueSkeletonBox(
                        width: 72,
                        height: 22,
                        borderRadius: AppRadius.radiusPill,
                        darkMode: darkMode,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MagiqueSkeletonBox(width: 210, height: 12, darkMode: darkMode),
                  const SizedBox(height: AppSpacing.xs),
                  MagiqueSkeletonBox(width: 120, height: 12, darkMode: darkMode),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.md,
      ),
      child: Column(
        children: List.generate(rows, (rowIndex) {
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: darkMode ? const Color(0xFF232A38) : AppColors.borderLight,
                  width: 0.7,
                ),
              ),
            ),
            child: Row(
              children: List.generate(colCount, (colIndex) {
                final isLast = colIndex == colCount - 1;
                return Expanded(
                  flex: colIndex == 0 ? 2 : 1,
                  child: Padding(
                    padding: EdgeInsets.only(right: isLast ? 0 : AppSpacing.base),
                    child: MagiqueSkeletonBox(
                      height: colIndex == 0 ? 15 : 13,
                      borderRadius: isLast ? AppRadius.radiusPill : AppRadius.radiusSm,
                      darkMode: darkMode,
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }
}

/// 4-card executive KPI shimmer placeholder strip.
class MagiqueKpiSkeletonStrip extends StatelessWidget {
  final int cardCount;
  final bool darkMode;

  const MagiqueKpiSkeletonStrip({
    super.key,
    this.cardCount = 4,
    this.darkMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = isMobile ? 2 : cardCount;
        final spacing = AppSpacing.md;
        final itemWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: List.generate(
            cardCount,
            (_) => Container(
              width: itemWidth,
              padding: AppSpacing.paddingBase,
              decoration: BoxDecoration(
                color: darkMode ? const Color(0xFF141820) : AppColors.cardSurface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(
                  color: darkMode ? const Color(0xFF232A38) : AppColors.borderLight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MagiqueSkeletonBox(width: 88, height: 11, darkMode: darkMode),
                  const SizedBox(height: AppSpacing.sm),
                  MagiqueSkeletonBox(width: 124, height: 22, darkMode: darkMode),
                  const SizedBox(height: AppSpacing.xs),
                  MagiqueSkeletonBox(width: 68, height: 10, darkMode: darkMode),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class MagiqueChartSkeleton extends StatelessWidget {
  final int bars;
  final double height;
  final bool darkMode;

  const MagiqueChartSkeleton({
    super.key,
    this.bars = 7,
    this.height = 150,
    this.darkMode = false,
  });

  @override
  Widget build(BuildContext context) {
    const barHeights = [0.48, 0.7, 0.55, 0.88, 0.64, 0.78, 0.4];
    final count = bars.clamp(3, 12).toInt();
    return Container(
      padding: AppSpacing.paddingBase,
      decoration: BoxDecoration(
        color: darkMode ? const Color(0xFF141820) : AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(
          color: darkMode ? const Color(0xFF232A38) : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MagiqueSkeletonBox(width: 150, height: 15, darkMode: darkMode),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(count, (index) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: MagiqueSkeletonBox(
                        height: height * barHeights[index % barHeights.length],
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(5),
                        ),
                        darkMode: darkMode,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          MagiqueSkeletonBox(width: 112, height: 10, darkMode: darkMode),
        ],
      ),
    );
  }
}
