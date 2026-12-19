import 'dart:math' as math;
import 'package:flutter/material.dart';

class SalesChart extends StatefulWidget {
  final List<String> labels;
  final List<double> values;
  final List<String> details;
  final bool trend;
  final Color color;
  const SalesChart({super.key, required this.labels, required this.values,
    required this.details, required this.trend, required this.color});
  @override
  State<SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<SalesChart> {
  int? selected = 0;
  @override
  void didUpdateWidget(covariant SalesChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (selected != null && selected! >= widget.values.length) selected = null;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.values.isEmpty) return const SizedBox.shrink();
    final height = widget.trend ? 220.0 : math.max(80.0, widget.values.length * 42.0 + 12);
    final foreground = Theme.of(context).colorScheme.onSurface;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) => GestureDetector(
        onTapDown: (event) {
          final count = widget.values.length;
          final index = widget.trend
              ? (((event.localPosition.dx - 50) / math.max(1.0, box.maxWidth - 64)) * (count - 1)).round()
              : ((event.localPosition.dy - 4) / 42).floor();
          setState(() => selected = index.clamp(0, count - 1));
        },
        child: CustomPaint(size: Size(box.maxWidth, height), painter: _SalesPainter(
          labels: widget.labels, values: widget.values, trend: widget.trend,
          color: widget.color, foreground: foreground, selected: selected,
        )),
      )),
      if (selected != null && selected! < widget.details.length)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(widget.details[selected!],
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: widget.color))),
    ]);
  }
}

class _SalesPainter extends CustomPainter {
  final List<String> labels;
  final List<double> values;
  final bool trend;
  final Color color, foreground;
  final int? selected;
  _SalesPainter({required this.labels, required this.values, required this.trend,
    required this.color, required this.foreground, required this.selected});

  void label(Canvas canvas, String value, Offset position, double width, {bool right = false}) {
    if (width <= 0) return;
    final p = TextPainter(text: TextSpan(text: value, style: TextStyle(fontSize: 10, color: foreground.withValues(alpha: .72))),
      textDirection: TextDirection.ltr, maxLines: 1, ellipsis: '…',
      textAlign: right ? TextAlign.right : TextAlign.left)..layout(maxWidth: width);
    p.paint(canvas, position);
  }

  String compact(double v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(1)}M' :
    v >= 1000 ? '${(v / 1000).toStringAsFixed(0)}K' : v.toStringAsFixed(0);

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = values.fold<double>(1, (a, b) => math.max(a, b));
    final grid = Paint()..color = foreground.withValues(alpha: .12)..strokeWidth = 1;
    if (trend) {
      final plot = Rect.fromLTRB(50, 10, math.max(51.0, size.width - 14), size.height - 27);
      for (var i = 0; i <= 4; i++) {
        final y = plot.bottom - plot.height * i / 4;
        canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
        label(canvas, compact(maxValue * i / 4), Offset(0, y - 6), 43, right: true);
      }
      final points = List.generate(values.length, (i) => Offset(
        values.length == 1 ? plot.center.dx : plot.left + plot.width * i / (values.length - 1),
        plot.bottom - plot.height * values[i] / maxValue));
      final line = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        line.lineTo(p.dx, p.dy);
      }
      final area = Path.from(line)..lineTo(points.last.dx, plot.bottom)..lineTo(points.first.dx, plot.bottom)..close();
      canvas.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: .38), color.withValues(alpha: .03)]).createShader(plot));
      canvas.drawPath(line, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round);
      for (var i = 0; i < points.length; i++) {
        if (points.length <= 10 || selected == i) canvas.drawCircle(points[i], selected == i ? 6 : 3.5, Paint()..color = color);
        if (i == 0 || i == points.length - 1 || (points.length <= 8) || i % 7 == 0) {
          final text = labels[i];
          label(canvas, text, Offset((points[i].dx - 18).clamp(0.0, math.max(0.0, size.width - 36)), plot.bottom + 7), 36);
        }
      }
    } else {
      final left = math.min(132.0, size.width * .40);
      final width = math.max(1.0, size.width - left - 12);
      for (var i = 0; i < values.length; i++) {
        final y = 4.0 + i * 42;
        label(canvas, labels[i], Offset(0, y + 9), left - 8);
        final track = RRect.fromRectAndRadius(Rect.fromLTWH(left, y + 5, width, 22), const Radius.circular(6));
        canvas.drawRRect(track, Paint()..color = foreground.withValues(alpha: .07));
        final bar = Rect.fromLTWH(left, y + 5, width * values[i] / maxValue, 22);
        if (bar.width > 0) canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(6)), Paint()
          ..shader = LinearGradient(colors: [color, Color.lerp(color, Colors.white, .30)!]).createShader(bar));
        if (selected == i) canvas.drawRRect(track, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1.5);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _SalesPainter oldDelegate) => true;
}
