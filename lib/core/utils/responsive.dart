import 'dart:math' as math;
import 'package:flutter/material.dart';

class Responsive {
  static const double mobileBreakpoint = 640;
  static const double tabletBreakpoint = 1024;
  static const double wideDesktopBreakpoint = 1360;
  static const double maxContentWidth = 1480;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < mobileBreakpoint;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= mobileBreakpoint && width < tabletBreakpoint;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletBreakpoint;

  static bool isWideDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wideDesktopBreakpoint;

  static EdgeInsets pagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < mobileBreakpoint) {
      return const EdgeInsets.symmetric(horizontal: 14, vertical: 16);
    } else if (width < tabletBreakpoint) {
      return const EdgeInsets.symmetric(horizontal: 22, vertical: 20);
    }
    return const EdgeInsets.symmetric(horizontal: 30, vertical: 24);
  }

  /// Computes a safe dialog width that never overflows small mobile viewports
  /// while preserving the desired [maxWidth] on tablet, desktop, and web.
  static double dialogWidth(
    BuildContext context, {
    double maxWidth = 520,
    double horizontalInset = 48,
  }) {
    final available = math.max(240.0, MediaQuery.sizeOf(context).width - horizontalInset);
    return math.min(maxWidth, available);
  }

  /// Safe inset padding for Dialog / AlertDialog across mobile and desktop.
  static EdgeInsets dialogInsetPadding(BuildContext context) {
    if (isMobile(context)) {
      return const EdgeInsets.symmetric(horizontal: 14, vertical: 20);
    }
    return const EdgeInsets.symmetric(horizontal: 32, vertical: 24);
  }

  static int gridColumns(
    BuildContext context, {
    int mobile = 1,
    int tablet = 2,
    int desktop = 2,
    int wide = 4,
  }) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < mobileBreakpoint) return mobile;
    if (width < tabletBreakpoint) return tablet;
    if (width < wideDesktopBreakpoint) return desktop;
    return wide;
  }
}

/// Centers ultra-wide web/desktop workspace content while remaining full-width
/// on mobile, tablet, and standard desktop viewports.
class ResponsiveContentContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveContentContainer({
    super.key,
    required this.child,
    this.maxWidth = Responsive.maxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final int desktopColumns;
  final int tabletColumns;
  final int mobileColumns;
  final double spacing;
  final double runSpacing;
  final bool useIntrinsicHeight;

  const ResponsiveGrid({
    super.key,
    required this.children,
    this.desktopColumns = 2,
    this.tabletColumns = 2,
    this.mobileColumns = 1,
    this.spacing = 18,
    this.runSpacing = 18,
    this.useIntrinsicHeight = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int cols = desktopColumns;
        if (width < 560) {
          cols = mobileColumns;
        } else if (width < 900 || (desktopColumns >= 4 && width < 1040)) {
          cols = tabletColumns;
        }

        if (cols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: runSpacing),
                children[i],
              ],
            ],
          );
        }

        final List<Widget> rows = [];
        for (int i = 0; i < children.length; i += cols) {
          final rowChildren = <Widget>[];
          for (int j = 0; j < cols; j++) {
            if (j > 0) rowChildren.add(SizedBox(width: spacing));
            if (i + j < children.length) {
              rowChildren.add(Expanded(child: children[i + j]));
            } else {
              rowChildren.add(const Expanded(child: SizedBox.shrink()));
            }
          }
          if (i > 0) rows.add(SizedBox(height: runSpacing));
          final rowWidget = Row(
            crossAxisAlignment: useIntrinsicHeight
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.start,
            children: rowChildren,
          );
          rows.add(
            useIntrinsicHeight
                ? IntrinsicHeight(child: rowWidget)
                : rowWidget,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}
