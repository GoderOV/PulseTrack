import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ChartBarItem {
  final String label;
  final double value;
  final Color? color;

  ChartBarItem(this.label, this.value, {this.color});
}

class SimpleBarChart extends StatelessWidget {
  final List<ChartBarItem> items;
  final double? maxVal;
  final String suffix;
  final double height;
  final Color? defaultColor;

  const SimpleBarChart({
    super.key,
    required this.items,
    this.maxVal,
    this.suffix = '',
    this.height = 190,
    this.defaultColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    if (items.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(child: Text('Нет данных', style: TextStyle(color: c.muted))),
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 560),
      curve: Curves.easeOutCubic,
      builder: (_, progress, __) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _BarChartPainter(
            items: items,
            maxVal: maxVal,
            suffix: suffix,
            progress: progress,
            c: c,
            defaultColor: defaultColor ?? c.ink,
          ),
        ),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<ChartBarItem> items;
  final double? maxVal;
  final String suffix;
  final double progress;
  final PlannerColors c;
  final Color defaultColor;

  _BarChartPainter({
    required this.items,
    this.maxVal,
    required this.suffix,
    required this.progress,
    required this.c,
    required this.defaultColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padTop = 24.0;
    const padBottom = 26.0;
    const padLeft = 38.0;
    const padRight = 10.0;
    final chartW = size.width - padLeft - padRight;
    final chartH = size.height - padTop - padBottom;
    if (chartW <= 0 || chartH <= 0) return;

    final computedMax = maxVal ?? math.max(1.0, items.fold<double>(0.0, (prev, el) => math.max(prev, el.value)));

    final gridPaint = Paint()
      ..color = c.borderStrong
      ..strokeWidth = 0.8;

    for (int i = 0; i <= 4; i++) {
      final y = padTop + (chartH / 4) * i;
      canvas.drawLine(Offset(padLeft, y), Offset(size.width - padRight, y), gridPaint);
      final lblVal = (computedMax * (1 - i / 4)).round().toString();
      _drawText(canvas, lblVal, Offset(padLeft - 8, y - 6), alignRight: true, color: c.muted, fontSize: 10);
    }

    final step = chartW / items.length;
    final barW = math.min(34.0, math.max(8.0, step * 0.56));

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final ratio = ((item.value / computedMax) * progress).clamp(0.0, 1.0);
      final h = item.value > 0 ? math.max(4.0, ratio * chartH) : 3.0;
      final x = padLeft + i * step + (step - barW) / 2;
      final y = padTop + chartH - h;

      // Background track pill
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, padTop, barW, chartH), const Radius.circular(8)),
        Paint()..color = c.well.withOpacity(0.55),
      );

      final barColor = item.value > 0 ? (item.color ?? defaultColor) : c.well;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, barW, h), const Radius.circular(8)),
        Paint()..color = barColor,
      );

      if (item.value > 0 && progress > 0.7) {
        final valText = '${item.value.toStringAsFixed(item.value % 1 == 0 ? 0 : 1)}$suffix';
        _drawText(canvas, valText, Offset(x + barW / 2, y - 15), center: true, color: c.ink, fontSize: 9.5, bold: true);
      }

      _drawText(canvas, item.label, Offset(x + barW / 2, size.height - 17), center: true, color: c.muted, fontSize: 10);
    }
  }

  void _drawText(Canvas canvas, String text, Offset pos,
      {bool center = false, bool alignRight = false, required Color color, double fontSize = 11, bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: bold ? FontWeight.w700 : FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    double dx = pos.dx;
    if (center) dx -= tp.width / 2;
    if (alignRight) dx -= tp.width;
    tp.paint(canvas, Offset(dx, pos.dy));
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.items != items || oldDelegate.c != c;
}

class DonutProgressChart extends StatelessWidget {
  final double percent;
  final double size;
  final String subtitle;
  final Color? color;
  final bool inverted;

  const DonutProgressChart({
    super.key,
    required this.percent,
    this.size = 132,
    this.subtitle = 'ЦЕЛЬ',
    this.color,
    this.inverted = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final clamped = percent.clamp(0.0, 100.0);
    final fgColor = color ?? (clamped >= 100 ? c.good : (inverted ? c.inkCardFill : c.ink));
    final trackColor = inverted ? c.inkCardTrack : c.well;
    final textColor = inverted ? c.inkCardText : c.ink;
    final subColor = inverted ? c.inkCardMuted : c.muted;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: clamped),
      duration: const Duration(milliseconds: 620),
      curve: Curves.easeOutCubic,
      builder: (_, val, __) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _DonutPainter(percent: val, fgColor: fgColor, trackColor: trackColor),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${val.round()}%',
                  style: TextStyle(
                    fontSize: size * 0.19,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: size * 0.075, letterSpacing: 0.7, fontWeight: FontWeight.w600, color: subColor),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double percent;
  final Color fgColor;
  final Color trackColor;

  _DonutPainter({required this.percent, required this.fgColor, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = math.max(8.0, size.width * 0.095);
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (percent > 0.2) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        (percent / 100) * math.pi * 2,
        false,
        Paint()
          ..color = fgColor
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.percent != percent || oldDelegate.fgColor != fgColor;
}

class SimpleLineChart extends StatelessWidget {
  final List<ChartBarItem> points;
  final double height;
  final Color? lineColor;

  const SimpleLineChart({super.key, required this.points, this.height = 190, this.lineColor});

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    if (points.length < 2) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Добавьте минимум 2 замера для графика динамики',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 13),
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LineChartPainter(points: points, lineColor: lineColor ?? c.good, c: c),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<ChartBarItem> points;
  final Color lineColor;
  final PlannerColors c;

  _LineChartPainter({required this.points, required this.lineColor, required this.c});

  @override
  void paint(Canvas canvas, Size size) {
    const padTop = 20.0;
    const padBottom = 26.0;
    const padLeft = 42.0;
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
      ..color = c.borderStrong
      ..strokeWidth = 0.8;

    for (int i = 0; i <= 3; i++) {
      final y = padTop + (h / 3) * i;
      canvas.drawLine(Offset(padLeft, y), Offset(size.width - padRight, y), gridPaint);
      final v = maxV - (maxV - minV) * (i / 3);
      final tp = TextPainter(
        text: TextSpan(text: v.toStringAsFixed(1), style: TextStyle(color: c.muted, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padLeft - tp.width - 7, y - 6));
    }

    final path = Path();
    final areaPath = Path();
    final coords = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = padLeft + (w * i / (points.length - 1));
      final norm = (points[i].value - minV) / (maxV - minV);
      final y = padTop + h - norm * h;
      coords.add(Offset(x, y));
      if (i == 0) {
        path.moveTo(x, y);
        areaPath.moveTo(x, padTop + h);
        areaPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        areaPath.lineTo(x, y);
      }
    }
    areaPath.lineTo(coords.last.dx, padTop + h);
    areaPath.close();

    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lineColor.withOpacity(0.24), lineColor.withOpacity(0.0)],
        ).createShader(Rect.fromLTWH(padLeft, padTop, w, h)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    for (int i = 0; i < coords.length; i++) {
      final pt = coords[i];
      canvas.drawCircle(pt, 4.5, Paint()..color = c.surface);
      canvas.drawCircle(pt, 3.2, Paint()..color = lineColor);

      if (points.length <= 10 || i == 0 || i == coords.length - 1 || i % (points.length ~/ 5) == 0) {
        final tp = TextPainter(
          text: TextSpan(text: points[i].label, style: TextStyle(color: c.muted, fontSize: 9.5)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(pt.dx - tp.width / 2, size.height - 17));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.c != c;
}
