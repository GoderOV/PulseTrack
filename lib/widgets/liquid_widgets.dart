import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'info_button.dart';

/// Animated glass of water with flowing sine-wave liquid & rising bubbles.
class LiquidWaterGlass extends StatefulWidget {
  final double progress;
  final double width;
  final double height;
  final Color waterColor;
  final Color glassBorderColor;

  const LiquidWaterGlass({
    super.key,
    required this.progress,
    this.width = 74,
    this.height = 104,
    this.waterColor = const Color(0xFF5C9BD6),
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
      duration: const Duration(milliseconds: 620),
      curve: Curves.easeOutCubic,
      builder: (context, level, _) {
        return AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) => SizedBox(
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
          ),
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

  _WaterGlassPainter({required this.level, required this.phase, required this.waterColor, required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final glassPath = Path()
      ..moveTo(w * 0.12, h * 0.06)
      ..lineTo(w * 0.88, h * 0.06)
      ..lineTo(w * 0.78, h * 0.94)
      ..quadraticBezierTo(w * 0.50, h * 0.99, w * 0.22, h * 0.94)
      ..close();

    canvas.drawPath(glassPath, Paint()..color = borderColor.withOpacity(0.14));

    if (level > 0.01) {
      canvas.save();
      canvas.clipPath(glassPath);

      final waterTop = h * (0.94 - 0.82 * level);
      final backWave = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 2) {
        backWave.lineTo(x, waterTop + math.sin((x / w) * 2 * math.pi + phase + 1.5) * 3.2);
      }
      backWave
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(backWave, Paint()..color = waterColor.withOpacity(0.42));

      final frontWave = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 2) {
        frontWave.lineTo(x, waterTop + math.sin((x / w) * 2 * math.pi + phase) * 4.0);
      }
      frontWave
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(frontWave, Paint()..color = waterColor.withOpacity(0.90));

      final bubblePaint = Paint()..color = Colors.white.withOpacity(0.42);
      for (int i = 0; i < 3; i++) {
        final bx = w * (0.30 + i * 0.20);
        final by = h * 0.90 - (((phase / (2 * math.pi)) + i * 0.33) % 1.0) * (h * 0.72 * level);
        if (by > waterTop + 5) canvas.drawCircle(Offset(bx, by), 2.0 + (i % 2), bubblePaint);
      }
      canvas.restore();
    }

    canvas.drawLine(
      Offset(w * 0.21, h * 0.14),
      Offset(w * 0.28, h * 0.86),
      Paint()
        ..color = Colors.white.withOpacity(0.32)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      glassPath,
      Paint()
        ..color = borderColor.withOpacity(0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterGlassPainter oldDelegate) =>
      oldDelegate.level != level || oldDelegate.phase != phase;
}

/// Dual Front + Back anatomical human muscle heatmap (inspired by Haeju / @haejuicyy).
class BodyMuscleHeatmap extends StatefulWidget {
  final double chestScore;
  final double coreScore;
  final double armsScore;
  final double legsScore;
  final double height;
  final bool showLegend;

  const BodyMuscleHeatmap({
    super.key,
    required this.chestScore,
    required this.coreScore,
    required this.armsScore,
    required this.legsScore,
    this.height = 170,
    this.showLegend = false,
  });

  @override
  State<BodyMuscleHeatmap> createState() => _BodyMuscleHeatmapState();
}

class _BodyMuscleHeatmapState extends State<BodyMuscleHeatmap> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final figure = AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) => SizedBox(
        width: widget.height * 1.08,
        height: widget.height,
        child: CustomPaint(
          painter: _DualBodyPainter(
            chest: widget.chestScore.clamp(0.0, 1.0),
            core: widget.coreScore.clamp(0.0, 1.0),
            arms: widget.armsScore.clamp(0.0, 1.0),
            legs: widget.legsScore.clamp(0.0, 1.0),
            pulse: _pulse.value,
            baseColor: c.well,
            outlineColor: c.ink.withValues(alpha: 0.45),
            labelColor: c.muted,
          ),
        ),
      ),
    );

    if (!widget.showLegend) return figure;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 10,
      children: [
        figure,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _legendDot('Грудь / плечи', const Color(0xFFE05A47), widget.chestScore, c),
            const SizedBox(height: 6),
            _legendDot('Спина / руки', const Color(0xFF4A8FE7), widget.armsScore, c),
            const SizedBox(height: 6),
            _legendDot('Кор / пресс', const Color(0xFF3DA35D), widget.coreScore, c),
            const SizedBox(height: 6),
            _legendDot('Ноги / кардио', const Color(0xFFD99B26), widget.legsScore, c),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(String name, Color color, double score, PlannerColors c) {
    final pct = (score.clamp(0.0, 1.0) * 100).round();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: pct > 0 ? color : c.well, shape: BoxShape.circle, border: Border.all(color: c.ink.withValues(alpha: 0.25)))),
        const SizedBox(width: 6),
        Text('$name: $pct%', style: TextStyle(fontSize: 11.5, color: c.muted, fontWeight: FontWeight.w500)),
      ],
    );
  }
}

class _DualBodyPainter extends CustomPainter {
  final double chest;
  final double core;
  final double arms;
  final double legs;
  final double pulse;
  final Color baseColor;
  final Color outlineColor;
  final Color labelColor;

  _DualBodyPainter({
    required this.chest,
    required this.core,
    required this.arms,
    required this.legs,
    required this.pulse,
    required this.baseColor,
    required this.outlineColor,
    required this.labelColor,
  });

  Color _zoneColor(double score, Color activeColor) {
    if (score <= 0.01) return baseColor;
    final alpha = (0.45 + score * 0.42 + pulse * 0.12).clamp(0.0, 1.0);
    return activeColor.withValues(alpha: alpha);
  }

  void _paintSilhouette(Canvas canvas, double ox, double w, double h, bool isBack) {
    final stroke = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    void fillPath(Path p, Color col) {
      canvas.drawPath(p, Paint()..color = col);
      canvas.drawPath(p, stroke);
    }

    // Head + Neck
    canvas.drawOval(Rect.fromCenter(center: Offset(ox + w * 0.5, h * 0.085), width: w * 0.20, height: h * 0.115), Paint()..color = baseColor);
    canvas.drawOval(Rect.fromCenter(center: Offset(ox + w * 0.5, h * 0.085), width: w * 0.20, height: h * 0.115), stroke);

    // Torso upper (Chest on front, Upper Back/Lats on back)
    final upper = Path()
      ..moveTo(ox + w * 0.27, h * 0.18)
      ..quadraticBezierTo(ox + w * 0.50, h * 0.15, ox + w * 0.73, h * 0.18)
      ..lineTo(ox + w * 0.67, h * 0.34)
      ..lineTo(ox + w * 0.33, h * 0.34)
      ..close();
    fillPath(upper, isBack ? _zoneColor(arms, const Color(0xFF4A8FE7)) : _zoneColor(chest, const Color(0xFFE05A47)));

    // Core / Lower back
    final mid = Path()
      ..moveTo(ox + w * 0.33, h * 0.35)
      ..lineTo(ox + w * 0.67, h * 0.35)
      ..lineTo(ox + w * 0.64, h * 0.52)
      ..quadraticBezierTo(ox + w * 0.50, h * 0.55, ox + w * 0.36, h * 0.52)
      ..close();
    fillPath(mid, _zoneColor(core, const Color(0xFF3DA35D)));

    // Left & Right Arms (tapered deltoid -> forearm)
    final armColor = _zoneColor(arms, const Color(0xFF4A8FE7));
    final lArm = Path()
      ..moveTo(ox + w * 0.25, h * 0.185)
      ..lineTo(ox + w * 0.16, h * 0.22)
      ..lineTo(ox + w * 0.10, h * 0.49)
      ..lineTo(ox + w * 0.18, h * 0.50)
      ..lineTo(ox + w * 0.24, h * 0.31)
      ..close();
    fillPath(lArm, armColor);

    final rArm = Path()
      ..moveTo(ox + w * 0.75, h * 0.185)
      ..lineTo(ox + w * 0.84, h * 0.22)
      ..lineTo(ox + w * 0.90, h * 0.49)
      ..lineTo(ox + w * 0.82, h * 0.50)
      ..lineTo(ox + w * 0.76, h * 0.31)
      ..close();
    fillPath(rArm, armColor);

    // Left & Right Legs (tapered quad/hamstring -> calf)
    final legColor = _zoneColor(legs, const Color(0xFFD99B26));
    final lLeg = Path()
      ..moveTo(ox + w * 0.35, h * 0.54)
      ..lineTo(ox + w * 0.48, h * 0.55)
      ..lineTo(ox + w * 0.45, h * 0.90)
      ..lineTo(ox + w * 0.35, h * 0.90)
      ..lineTo(ox + w * 0.31, h * 0.69)
      ..close();
    fillPath(lLeg, legColor);

    final rLeg = Path()
      ..moveTo(ox + w * 0.65, h * 0.54)
      ..lineTo(ox + w * 0.52, h * 0.55)
      ..lineTo(ox + w * 0.55, h * 0.90)
      ..lineTo(ox + w * 0.65, h * 0.90)
      ..lineTo(ox + w * 0.69, h * 0.69)
      ..close();
    fillPath(rLeg, legColor);

    final tp = TextPainter(
      text: TextSpan(text: isBack ? 'Спина' : 'Перед', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: labelColor)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(ox + w * 0.5 - tp.width / 2, h * 0.925));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final singleW = size.width * 0.46;
    _paintSilhouette(canvas, 0, singleW, size.height, false);
    _paintSilhouette(canvas, size.width * 0.54, singleW, size.height, true);
  }

  @override
  bool shouldRepaint(covariant _DualBodyPainter oldDelegate) =>
      oldDelegate.pulse != pulse ||
      oldDelegate.chest != chest ||
      oldDelegate.core != core ||
      oldDelegate.arms != arms ||
      oldDelegate.legs != legs ||
      oldDelegate.baseColor != baseColor;
}

class StaggerReveal extends StatelessWidget {
  final Widget child;
  final int delayMs;

  const StaggerReveal({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 380 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: c),
      ),
      child: child,
    );
  }
}

/// Fully DB-backed, customizable Focus Mind Map (ZERO hardcoded personal goals!).
class FocusMindMapCard extends StatefulWidget {
  final int year;
  const FocusMindMapCard({super.key, required this.year});

  @override
  State<FocusMindMapCard> createState() => _FocusMindMapCardState();
}

class _FocusMindMapCardState extends State<FocusMindMapCard> {
  final _db = DbHelper.instance;
  List<FocusGoal> _goals = [];
  String? _selectedBranch;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FocusMindMapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year) _load();
  }

  Future<void> _load() async {
    final goals = await _db.getFocusGoals(widget.year);
    if (!mounted) return;
    setState(() {
      _goals = goals;
      _loading = false;
      final branches = goals.map((g) => g.branch).toSet();
      if (_selectedBranch != null && !branches.contains(_selectedBranch)) {
        _selectedBranch = branches.isEmpty ? null : branches.first;
      } else if (_selectedBranch == null && branches.isNotEmpty) {
        _selectedBranch = branches.first;
      }
    });
  }

  Future<void> _openAddGoalDialog() async {
    final branches = _goals.map((g) => g.branch).toSet().toList();
    final branchCtrl = TextEditingController(text: _selectedBranch ?? (branches.isNotEmpty ? branches.first : 'Здоровье и спорт'));
    final titleCtrl = TextEditingController();
    final c = PlannerColors.of(context);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Добавить цель в карту фокуса', style: TextStyle(color: c.ink)),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(controller: branchCtrl, decoration: const InputDecoration(labelText: 'Направление (ветка)')),
              if (branches.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: branches.map((b) => ActionChip(label: Text(b, style: const TextStyle(fontSize: 11.5)), onPressed: () => branchCtrl.text = b)).toList(),
                ),
              ],
              const SizedBox(height: 12),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Цель / задача на год')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Добавить')),
        ],
      ),
    );
    if (ok == true && branchCtrl.text.trim().isNotEmpty && titleCtrl.text.trim().isNotEmpty) {
      await _db.addFocusGoal(FocusGoal(year: widget.year, branch: branchCtrl.text.trim(), title: titleCtrl.text.trim()));
      _selectedBranch = branchCtrl.text.trim();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final branches = _goals.map((g) => g.branch).toSet().toList();
    final activeGoals = _selectedBranch == null ? <FocusGoal>[] : _goals.where((g) => g.branch == _selectedBranch).toList();
    final doneCount = _goals.where((g) => g.isDone).length;

    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Карта фокуса (${widget.year})', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
              const SizedBox(width: 8),
              const InfoIconButton(
                title: 'Карта фокуса (Mind Map)',
                summary: 'Ваши личные годовые цели, разложенные по направлениям. Всё хранится локально и полностью редактируется.',
                howToUse: [
                  'Нажмите «+ Цель», чтобы создать новую цель или целое направление (ветку).',
                  'Переключайтесь между ветками, отмечайте выполненные цели галочкой.',
                  'Удаляйте неактуальные цели крестиком.',
                ],
              ),
              const Spacer(),
              Text('$doneCount / ${_goals.length}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted)),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: _openAddGoalDialog,
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Цель'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (_goals.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text('Добавьте свои направления и цели на ${widget.year} год.', style: TextStyle(color: c.muted)),
              ),
            )
          else ...[
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                decoration: BoxDecoration(color: c.pillBg, borderRadius: BorderRadius.circular(99), boxShadow: c.shadow),
                child: Text('ФОКУС ${widget.year}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 0.9, color: c.pillFg)),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: branches.map((branch) {
                  final active = _selectedBranch == branch;
                  final bGoals = _goals.where((g) => g.branch == branch).toList();
                  final bDone = bGoals.where((g) => g.isDone).length;
                  return InkWell(
                    onTap: () => setState(() => _selectedBranch = branch),
                    borderRadius: BorderRadius.circular(99),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? c.goodSoft : c.raised,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: active ? c.good : c.borderStrong),
                      ),
                      child: Text(
                        '$branch ($bDone/${bGoals.length})',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: active ? c.good : c.ink),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
                child: Column(
                  children: activeGoals.map((g) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () async {
                              await _db.toggleFocusGoal(g.id!, !g.isDone);
                              await _load();
                            },
                            borderRadius: BorderRadius.circular(99),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: g.isDone ? c.good : Colors.transparent,
                                border: Border.all(color: g.isDone ? c.good : c.muted, width: 1.6),
                              ),
                              child: g.isDone ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              g.title,
                              style: TextStyle(
                                fontSize: 13.2,
                                color: g.isDone ? c.muted : c.ink,
                                decoration: g.isDone ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close, size: 15, color: c.muted),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () async {
                              await _db.deleteFocusGoal(g.id!);
                              await _load();
                            },
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
