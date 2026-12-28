import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Animated glass of water with flowing sine-wave liquid (inspired by @haejuicyy Reel).
class LiquidWaterGlass extends StatefulWidget {
  final double progress; // 0.0 .. 1.0
  final double width;
  final double height;
  final Color waterColor;
  final Color glassBorderColor;

  const LiquidWaterGlass({
    super.key,
    required this.progress,
    this.width = 78,
    this.height = 108,
    this.waterColor = PlannerColors.sky,
    required this.glassBorderColor,
  });

  @override
  State<LiquidWaterGlass> createState() => _LiquidWaterGlassState();
}

class _LiquidWaterGlassState extends State<LiquidWaterGlass> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: widget.progress.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, level, _) {
        return AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            return SizedBox(
              width: widget.width,
              height: widget.height,
              child: CustomPaint(
                painter: _WaterGlassPainter(
                  level: level,
                  phase: _ctrl.value * 2 * math.pi,
                  waterColor: widget.waterColor,
                  borderColor: widget.glassBorderColor,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _WaterGlassPainter extends CustomPainter {
  final double level;
  final double phase;
  final Color waterColor;
  final Color borderColor;

  _WaterGlassPainter({
    required this.level,
    required this.phase,
    required this.waterColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Tapered glass silhouette
    final glassPath = Path()
      ..moveTo(w * 0.12, h * 0.06)
      ..lineTo(w * 0.88, h * 0.06)
      ..lineTo(w * 0.78, h * 0.94)
      ..quadraticBezierTo(w * 0.50, h * 0.99, w * 0.22, h * 0.94)
      ..close();

    // Subtle glass backdrop
    canvas.drawPath(
      glassPath,
      Paint()..color = borderColor.withOpacity(0.10),
    );

    if (level > 0.01) {
      canvas.save();
      canvas.clipPath(glassPath);

      final waterTop = h * (0.94 - 0.82 * level);

      // Back wave (softer)
      final backWave = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 2) {
        final y = waterTop + math.sin((x / w) * 2 * math.pi + phase + 1.4) * 3.5;
        backWave.lineTo(x, y);
      }
      backWave
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(backWave, Paint()..color = waterColor.withOpacity(0.45));

      // Front wave
      final frontWave = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 2) {
        final y = waterTop + math.sin((x / w) * 2 * math.pi + phase) * 4.2;
        frontWave.lineTo(x, y);
      }
      frontWave
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(frontWave, Paint()..color = waterColor.withOpacity(0.88));

      // Rising tiny bubbles
      final bubblePaint = Paint()..color = Colors.white.withOpacity(0.38);
      for (int i = 0; i < 3; i++) {
        final bx = w * (0.30 + i * 0.20);
        final by = h * 0.90 - (((phase / (2 * math.pi)) + i * 0.33) % 1.0) * (h * 0.75 * level);
        if (by > waterTop + 5) {
          canvas.drawCircle(Offset(bx, by), 2.0 + (i % 2), bubblePaint);
        }
      }

      canvas.restore();
    }

    // Specular glass highlight
    canvas.drawLine(
      Offset(w * 0.21, h * 0.14),
      Offset(w * 0.28, h * 0.86),
      Paint()
        ..color = Colors.white.withOpacity(0.28)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );

    // Glass rim & outline
    canvas.drawPath(
      glassPath,
      Paint()
        ..color = borderColor.withOpacity(0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterGlassPainter oldDelegate) =>
      oldDelegate.level != level || oldDelegate.phase != phase;
}

/// Minimalist human body activity silhouette highlighting trained muscle groups
/// (inspired by @haejuicyy & KINORA Reels).
class BodyMuscleHeatmap extends StatefulWidget {
  final double chestScore; // 0..1 (pushups, bench press, dips)
  final double coreScore; // 0..1 (abs, plank)
  final double armsScore; // 0..1 (pullups, rows, curls)
  final double legsScore; // 0..1 (squats, deadlift, running)
  final double height;

  const BodyMuscleHeatmap({
    super.key,
    required this.chestScore,
    required this.coreScore,
    required this.armsScore,
    required this.legsScore,
    this.height = 175,
  });

  @override
  State<BodyMuscleHeatmap> createState() => _BodyMuscleHeatmapState();
}

class _BodyMuscleHeatmapState extends State<BodyMuscleHeatmap> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        return SizedBox(
          width: widget.height * 0.58,
          height: widget.height,
          child: CustomPaint(
            painter: _BodyPainter(
              chest: widget.chestScore.clamp(0.0, 1.0),
              core: widget.coreScore.clamp(0.0, 1.0),
              arms: widget.armsScore.clamp(0.0, 1.0),
              legs: widget.legsScore.clamp(0.0, 1.0),
              pulse: _pulse.value,
              baseColor: c.surfaceAlt,
              outlineColor: c.border,
            ),
          ),
        );
      },
    );
  }
}

class _BodyPainter extends CustomPainter {
  final double chest;
  final double core;
  final double arms;
  final double legs;
  final double pulse;
  final Color baseColor;
  final Color outlineColor;

  _BodyPainter({
    required this.chest,
    required this.core,
    required this.arms,
    required this.legs,
    required this.pulse,
    required this.baseColor,
    required this.outlineColor,
  });

  Color _zoneColor(double score, Color activeColor) {
    if (score <= 0.01) return baseColor;
    final alpha = (0.38 + score * 0.45 + pulse * 0.14).clamp(0.0, 1.0);
    return activeColor.withOpacity(alpha);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    void drawZone(RRect rrect, Color fill) {
      canvas.drawRRect(rrect, Paint()..color = fill);
      canvas.drawRRect(rrect, stroke);
    }

    // Head
    final head = Rect.fromCenter(center: Offset(w * 0.5, h * 0.10), width: w * 0.24, height: h * 0.13);
    canvas.drawOval(head, Paint()..color = baseColor);
    canvas.drawOval(head, stroke);

    // Chest / Shoulders (Coral highlight when trained)
    drawZone(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.28, h * 0.20, w * 0.44, h * 0.15), const Radius.circular(10)),
      _zoneColor(chest, PlannerColors.coral),
    );

    // Core / Abs (Olive highlight)
    drawZone(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.32, h * 0.37, w * 0.36, h * 0.17), const Radius.circular(8)),
      _zoneColor(core, PlannerColors.olive),
    );

    // Left & Right Arms (Sky / Indigo highlight)
    final armFill = _zoneColor(arms, PlannerColors.sky);
    drawZone(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.11, h * 0.21, w * 0.14, h * 0.31), const Radius.circular(9)),
      armFill,
    );
    drawZone(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.75, h * 0.21, w * 0.14, h * 0.31), const Radius.circular(9)),
      armFill,
    );

    // Left & Right Legs (Indigo / Olive highlight)
    final legFill = _zoneColor(legs, PlannerColors.indigo);
    drawZone(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.30, h * 0.56, w * 0.18, h * 0.38), const Radius.circular(9)),
      legFill,
    );
    drawZone(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.52, h * 0.56, w * 0.18, h * 0.38), const Radius.circular(9)),
      legFill,
    );
  }

  @override
  bool shouldRepaint(covariant _BodyPainter oldDelegate) =>
      oldDelegate.pulse != pulse ||
      oldDelegate.chest != chest ||
      oldDelegate.core != core ||
      oldDelegate.arms != arms ||
      oldDelegate.legs != legs;
}

/// Staggered fade + slide reveal animation for Bento cards (@haejuicyy & Talmo style).
class StaggerReveal extends StatelessWidget {
  final Widget child;
  final int delayMs;

  const StaggerReveal({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 18),
          child: c,
        ),
      ),
      child: child,
    );
  }
}

/// Interactive Focus Mind Map widget (inspired by @notanotheragency.ai "NOT ANOTHER PLANNER").
class FocusMindMapCard extends StatefulWidget {
  final int year;
  const FocusMindMapCard({super.key, required this.year});

  @override
  State<FocusMindMapCard> createState() => _FocusMindMapCardState();
}

class _FocusMindMapCardState extends State<FocusMindMapCard> {
  String? _selectedBranch;

  static const _branches = <String, List<String>>{
    'Тело / Спорт': ['Отжимания и зал 4×/нед', 'Бег 3×/нед', 'Осанка и гибкость'],
    'Учёба / IT': ['Python, SQL, Linux, Git', 'Закрыть сессию УрФУ', 'Развивать PulseTrack'],
    'Режим / Сон': ['Сон 7.5–8.5 ч', 'Вода 2+ л/день', 'Подъём без срывов'],
    'Проекты / Рост': ['Портфолио на GitHub', 'Чтение 2 полки', 'Системность каждый день'],
  };

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final keys = _branches.keys.toList();
    final activeItems = _selectedBranch != null ? _branches[_selectedBranch]! : const <String>[];

    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Карта фокуса (Mind Map)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
              Text('${widget.year}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted)),
            ],
          ),
          const SizedBox(height: 16),
          // Center Hub Node
          Center(
            child: GestureDetector(
              onTap: () => setState(() => _selectedBranch = null),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                decoration: BoxDecoration(
                  color: c.pillBg,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: c.shadow,
                ),
                child: Text('ФОКУС ${widget.year}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: c.pillFg)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Branch Nodes
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: keys.map((branch) {
                final active = _selectedBranch == branch;
                return InkWell(
                  onTap: () => setState(() => _selectedBranch = active ? null : branch),
                  borderRadius: BorderRadius.circular(99),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: active ? c.good.withOpacity(0.18) : c.raised,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: active ? c.good : c.borderStrong),
                    ),
                    child: Text(
                      branch,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: active ? c.good : c.ink),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          // Animated Expanded Branch Details
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: _selectedBranch == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.border),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: activeItems
                            .map((goal) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: c.raised,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: c.border),
                                  ),
                                  child: Text('• $goal', style: TextStyle(fontSize: 12, color: c.ink)),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
