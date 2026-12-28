import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_widgets.dart';

/// 1:1 port of the "Итоги" analytics screen from @10019.8 Planner Reel.
class SummaryScreen extends StatefulWidget {
  final int year;
  final int month;

  const SummaryScreen({super.key, required this.year, required this.month});

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  final _db = DbHelper.instance;
  bool _loading = true;
  List<Habit> _habits = [];
  Map<String, Set<int>> _habitLogs = {};
  Map<String, SleepLevel> _sleepYear = {};
  List<WorkoutEntry> _workoutsYear = [];

  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
  static const _wheelAxes = ['Тело', 'Сон', 'Учёба', 'Вода', 'Питание', 'Фокус', 'Отдых', 'Рост'];
  List<double> _wheelScores = List.filled(8, 6.0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SummaryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year || oldWidget.month != widget.month) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final loadedWheel = List.generate(8, (i) => prefs.getDouble('life_wheel_$i') ?? 6.0);
    final habits = await _db.getHabits();
    final logs = await _db.getHabitLogsForMonth(widget.year, widget.month);
    final sleep = await _db.getSleepForYear(widget.year);
    final workouts = await _db.getWorkouts(year: widget.year);
    if (!mounted) return;
    setState(() {
      _wheelScores = loadedWheel;
      _habits = habits;
      _habitLogs = logs;
      _sleepYear = sleep;
      _workoutsYear = workouts;
      _loading = false;
    });
  }

  Future<void> _setWheelScore(int idx, double val) async {
    setState(() => _wheelScores[idx] = val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('life_wheel_$idx', val);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;

    final totalDone = _habitLogs.values.fold<int>(0, (s, set) => s + set.length);
    final totalGoals = _habits.length * daysInMonth;
    final ratePct = totalGoals > 0 ? ((totalDone / totalGoals) * 100).round() : 0;

    // Weekday completion rates for the pill vertical bar chart (with coral peak)
    final wdCounts = List<int>.filled(7, 0);
    final wdTotals = List<int>.filled(7, 0);
    for (int d = 1; d <= daysInMonth; d++) {
      final dt = DateTime(widget.year, widget.month, d);
      final wd = (dt.weekday - 1) % 7;
      final key = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      wdCounts[wd] += _habitLogs[key]?.length ?? 0;
      wdTotals[wd] += _habits.length;
    }
    final wdPcts = List.generate(7, (i) => wdTotals[i] > 0 ? (wdCounts[i] / wdTotals[i] * 100).round() : 0);
    final maxPct = wdPcts.reduce(math.max);
    final bestIdx = maxPct > 0 ? wdPcts.indexOf(maxPct) : 0;

    final narrow = MediaQuery.of(context).size.width < 880;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Итоги', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600, color: c.ink, letterSpacing: -0.8)),
                const SizedBox(height: 14),

                // 4-Column KPI Row
                GridView.count(
                  crossAxisCount: narrow ? 2 : 4,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: narrow ? 1.8 : 2.1,
                  children: [
                    _bigKpi(c, '$totalDone', 'Выполнено отметок'),
                    _bigKpi(c, '$ratePct%', 'Процент месяца'),
                    _bigKpi(c, '${_sleepYear.length}', 'Дней сна за ${widget.year}'),
                    _bigKpi(c, maxPct > 0 ? _weekdays[bestIdx] : '—', 'Лучший день недели'),
                  ],
                ),
                const SizedBox(height: 14),

                // Middle Split: Pill Bar Chart (peak = coral) + По сферам
                narrow
                    ? Column(
                        children: [
                          _pillBarCard(c, wdPcts, bestIdx),
                          const SizedBox(height: 14),
                          _spheresCard(c, daysInMonth),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: _pillBarCard(c, wdPcts, bestIdx)),
                          const SizedBox(width: 14),
                          Expanded(flex: 2, child: _spheresCard(c, daysInMonth)),
                        ],
                      ),
                const SizedBox(height: 14),

                // Life Wheel Radar Chart (@notanotheragency.ai style)
                const SizedBox(height: 14),
                StaggerReveal(delayMs: 120, child: _buildLifeWheelCard(c, narrow)),
                const SizedBox(height: 14),
                // Interactive Focus Mind Map (@notanotheragency.ai style)
                StaggerReveal(delayMs: 220, child: FocusMindMapCard(year: widget.year)),
                const SizedBox(height: 14),
                // Bottom Heatmap Card
                Container(
                  decoration: c.card(),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Сон и регулярность ${widget.year}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(52, (w) {
                            final start = DateTime(widget.year, 1, 1);
                            return Column(
                              children: List.generate(7, (r) {
                                final d = start.add(Duration(days: w * 7 + r));
                                final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                                final lvl = _sleepYear[key];
                                return Container(
                                  width: 12,
                                  height: 12,
                                  margin: const EdgeInsets.all(1.5),
                                  decoration: BoxDecoration(
                                    color: lvl?.color ?? c.emptyTile,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                );
                              }),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLifeWheelCard(PlannerColors c, bool narrow) {
    final avg = _wheelScores.reduce((a, b) => a + b) / _wheelScores.length;
    int minIdx = 0;
    for (int i = 1; i < _wheelScores.length; i++) {
      if (_wheelScores[i] < _wheelScores[minIdx]) minIdx = i;
    }

    final sliders = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...List.generate(_wheelAxes.length, (i) {
          return Row(
            children: [
              SizedBox(width: 68, child: Text(_wheelAxes[i], style: TextStyle(fontSize: 12.5, color: c.ink))),
              Expanded(
                child: Slider(
                  value: _wheelScores[i],
                  min: 1,
                  max: 10,
                  divisions: 9,
                  activeColor: PlannerColors.olive,
                  inactiveColor: c.surfaceAlt,
                  onChanged: (v) => _setWheelScore(i, v),
                ),
              ),
              SizedBox(width: 24, child: Text(_wheelScores[i].round().toString(), textAlign: TextAlign.right, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.ink))),
            ],
          );
        }),
        const SizedBox(height: 6),
        Text(
          'Ниже всего сейчас: ${_wheelAxes[minIdx]}. Начни с неё · avg ${avg.toStringAsFixed(1)}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: PlannerColors.coral),
        ),
      ],
    );

    final radar = Center(
      child: SizedBox(
        width: 220,
        height: 220,
        child: CustomPaint(
          painter: _RadarPainter(scores: _wheelScores, labels: _wheelAxes, c: c),
        ),
      ),
    );

    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Колесо баланса (Life Wheel)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 12),
          narrow
              ? Column(children: [radar, const SizedBox(height: 12), sliders])
              : Row(children: [Expanded(flex: 3, child: sliders), const SizedBox(width: 16), Expanded(flex: 2, child: radar)]),
        ],
      ),
    );
  }

  Widget _bigKpi(PlannerColors c, String val, String label) {
    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(val, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: c.ink, letterSpacing: -0.6)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ),
    );
  }

  Widget _pillBarCard(PlannerColors c, List<int> wdPcts, int bestIdx) {
    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('По дням недели', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 16),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(7, (i) {
                final pct = wdPcts[i];
                final isPeak = i == bestIdx && pct > 0;
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('$pct%', style: TextStyle(fontSize: 10.5, color: c.muted, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Container(
                      width: 26,
                      height: 98,
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                      child: Container(
                        width: 26,
                        height: math.max(6, pct * 0.98),
                        decoration: BoxDecoration(
                          color: isPeak ? PlannerColors.coral : c.ink,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(_weekdays[i], style: TextStyle(fontSize: 11, color: c.muted)),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _spheresCard(PlannerColors c, int daysInMonth) {
    final cats = <String, int>{};
    final catGoals = <String, int>{};
    for (final h in _habits) {
      catGoals[h.category] = (catGoals[h.category] ?? 0) + daysInMonth;
      int done = 0;
      for (final set in _habitLogs.values) {
        if (set.contains(h.id)) done++;
      }
      cats[h.category] = (cats[h.category] ?? 0) + done;
    }

    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('По сферам', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 12),
          if (catGoals.isEmpty)
            Text('Нет данных', style: TextStyle(color: c.muted))
          else
            ...catGoals.keys.map((k) {
              final g = catGoals[k]!;
              final d = cats[k] ?? 0;
              final pct = g > 0 ? d / g : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(k, style: TextStyle(fontSize: 12.5, color: c.ink)),
                        Text('${(pct * 100).round()}%', style: TextStyle(fontSize: 11.5, color: c.muted, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: pct.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: c.surfaceAlt,
                        color: pct >= 0.7 ? PlannerColors.olive : PlannerColors.coral,
                      ),
                    ),
                  ],
                ),
              );
            }),
          const Divider(height: 20),
          Text('Тренировок за год: ${_workoutsYear.length}', style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<double> scores;
  final List<String> labels;
  final PlannerColors c;

  _RadarPainter({required this.scores, required this.labels, required this.c});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.36;
    final n = scores.length;

    // Concentric rings
    final webPaint = Paint()
      ..color = c.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (int ring = 1; ring <= 4; ring++) {
      final r = radius * (ring / 4);
      final p = Path();
      for (int i = 0; i < n; i++) {
        final angle = -math.pi / 2 + (2 * math.pi * i / n);
        final pt = Offset(center.dx + r * math.cos(angle), center.dy + r * math.sin(angle));
        if (i == 0) {
          p.moveTo(pt.dx, pt.dy);
        } else {
          p.lineTo(pt.dx, pt.dy);
        }
      }
      p.close();
      canvas.drawPath(p, webPaint);
    }

    // Spokes & labels
    final poly = Path();
    for (int i = 0; i < n; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / n);
      final outer = Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle));
      canvas.drawLine(center, outer, webPaint);

      final vR = radius * (scores[i].clamp(0.0, 10.0) / 10.0);
      final pt = Offset(center.dx + vR * math.cos(angle), center.dy + vR * math.sin(angle));
      if (i == 0) {
        poly.moveTo(pt.dx, pt.dy);
      } else {
        poly.lineTo(pt.dx, pt.dy);
      }

      final lPt = Offset(center.dx + (radius + 20) * math.cos(angle), center.dy + (radius + 20) * math.sin(angle));
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: TextStyle(fontSize: 9.5, color: c.muted, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(lPt.dx - tp.width / 2, lPt.dy - tp.height / 2));
    }
    poly.close();

    canvas.drawPath(poly, Paint()..color = PlannerColors.olive.withOpacity(0.28)..style = PaintingStyle.fill);
    canvas.drawPath(poly, Paint()..color = PlannerColors.olive..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) => true;
}
