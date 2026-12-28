import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ChartBarItem {
  final String label;
  final double value;
  final Color color;

  ChartBarItem(this.label, this.value, {this.color = AppColors.accentBlue});
}

class SimpleBarChart extends StatelessWidget {
  final List<ChartBarItem> items;
  final double? maxVal;
  final String suffix;
  final double height;

  const SimpleBarChart({
    super.key,
    required this.items,
    this.maxVal,
    this.suffix = '',
    this.height = 190,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Text('Нет данных', style: TextStyle(color: AppColors.textSecondary))),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarChartPainter(items: items, maxVal: maxVal, suffix: suffix),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<ChartBarItem> items;
  final double? maxVal;
  final String suffix;

  _BarChartPainter({required this.items, this.maxVal, required this.suffix});

  @override
  void paint(Canvas canvas, Size size) {
    const padTop = 24.0;
    const padBottom = 26.0;
    const padLeft = 34.0;
    const padRight = 10.0;
    final chartW = size.width - padLeft - padRight;
    final chartH = size.height - padTop - padBottom;
    if (chartW <= 0 || chartH <= 0) return;

    final computedMax = maxVal ?? items.fold<double>(1.0, (prev, el) => math.max(prev, el.value));

    final gridPaint = Paint()
      ..color = AppColors.bgElevated
      ..strokeWidth = 1;

    for (int i = 0; i <= 4; i++) {
      final y = padTop + (chartH / 4) * i;
      canvas.drawLine(Offset(padLeft, y), Offset(size.width - padRight, y), gridPaint);
      final lblVal = (computedMax * (1 - i / 4)).round().toString();
      _drawText(canvas, lblVal, Offset(padLeft - 6, y - 6), alignRight: true, color: AppColors.textSecondary, fontSize: 10);
    }

    final step = chartW / items.length;
    final barW = math.min(36.0, math.max(8.0, step * 0.56));

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final ratio = (item.value / computedMax).clamp(0.0, 1.0);
      final h = math.max(2.0, ratio * chartH);
      final x = padLeft + i * step + (step - barW) / 2;
      final y = padTop + chartH - h;

      final rrect = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, barW, h), const Radius.circular(6));
      canvas.drawRRect(rrect, Paint()..color = item.color);

      if (item.value > 0) {
        final valText = '${item.value.toStringAsFixed(item.value % 1 == 0 ? 0 : 1)}$suffix';
        _drawText(canvas, valText, Offset(x + barW / 2, y - 16), center: true, color: AppColors.textPrimary, fontSize: 10, bold: true);
      }

      _drawText(canvas, item.label, Offset(x + barW / 2, size.height - 18), center: true, color: AppColors.textSecondary, fontSize: 10);
    }
  }

  void _drawText(Canvas canvas, String text, Offset pos,
      {bool center = false, bool alignRight = false, required Color color, double fontSize = 11, bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: bold ? FontWeight.w600 : FontWeight.w400),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    double dx = pos.dx;
    if (center) dx -= tp.width / 2;
    if (alignRight) dx -= tp.width;
    tp.paint(canvas, Offset(dx, pos.dy));
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) => true;
}

class DonutProgressChart extends StatelessWidget {
  final double percent;
  final double size;

  const DonutProgressChart({super.key, required this.percent, this.size = 148});

  @override
  Widget build(BuildContext context) {
    final clamped = percent.clamp(0.0, 100.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size(size, size), painter: _DonutPainter(clamped)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${clamped.toStringAsFixed(1)}%',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const Text('ВЫПОЛНЕНО', style: TextStyle(fontSize: 9.5, letterSpacing: 0.8, color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double percent;
  _DonutPainter(this.percent);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final bgPaint = Paint()
      ..color = AppColors.bgElevated
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);

    final fgPaint = Paint()
      ..color = AppColors.accentBlue
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    final sweep = (percent / 100) * math.pi * 2;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => oldDelegate.percent != percent;
}

class SimpleLineChart extends StatelessWidget {
  final List<ChartBarItem> points;
  final double height;
  final Color lineColor;

  const SimpleLineChart({super.key, required this.points, this.height = 170, this.lineColor = AppColors.accentGreen});

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text('Добавьте минимум 2 замера для графика динамики', style: TextStyle(color: AppColors.textSecondary)),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LineChartPainter(points: points, lineColor: lineColor)),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<ChartBarItem> points;
  final Color lineColor;
  _LineChartPainter({required this.points, required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    const padTop = 20.0;
    const padBottom = 26.0;
    const padLeft = 38.0;
    const padRight = 14.0;
    final w = size.width - padLeft - padRight;
    final h = size.height - padTop - padBottom;
    if (w <= 0 || h <= 0) return;

    double minV = points.map((e) => e.value).reduce(math.min);
    double maxV = points.map((e) => e.value).reduce(math.max);
    if ((maxV - minV).abs() < 0.001) {
      minV -= 1;
      maxV += 1;
    }

    final gridPaint = Paint()
      ..color = AppColors.bgElevated
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final y = padTop + (h / 3) * i;
      canvas.drawLine(Offset(padLeft, y), Offset(size.width - padRight, y), gridPaint);
      final v = maxV - (maxV - minV) * (i / 3);
      final tp = TextPainter(
        text: TextSpan(text: v.toStringAsFixed(1), style: const TextStyle(color: AppColors.textSecondary, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padLeft - tp.width - 6, y - 6));
    }

    final path = Path();
    final coords = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = padLeft + (w * i / (points.length - 1));
      final norm = (points[i].value - minV) / (maxV - minV);
      final y = padTop + h - norm * h;
      coords.add(Offset(x, y));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );

    final dotPaint = Paint()..color = lineColor;
    for (final c in coords) {
      canvas.drawCircle(c, 4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) => true;
}
