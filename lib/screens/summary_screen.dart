import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../services/health_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/info_button.dart';
import '../widgets/liquid_widgets.dart';
import '../widgets/talmo_ui.dart';

/// Analytics screen with AUTOMATED Life Wheel radar chart calculated directly
/// from real SQLite data, editable DB-backed Focus Mind Map, weekday pill bars,
/// sphere indicators, and 365-day sleep regularity heatmap.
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
  Map<String, int> _waterMonth = {};
  Map<String, List<CalendarTask>> _tasksMonth = {};
  Set<String> _foodDatesMonth = {};
  int _metricsCount = 0;
  int _waterGoal = 2500;

  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
  static const _wheelAxes = ['Сон', 'Привычки', 'Вода', 'Спорт', 'Питание', 'Задачи', 'Замеры', 'Ритм'];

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
    final prof = await UserProfileSettings.load();
    final habits = await _db.getHabits();
    final logs = await _db.getHabitLogsForMonth(widget.year, widget.month);
    final sleep = await _db.getSleepForYear(widget.year);
    final workouts = await _db.getWorkouts(year: widget.year);
    final water = await _db.getWaterForMonth(widget.year, widget.month);
    final tasks = await _db.getTasksForMonthMap(widget.year, widget.month);
    final foodDates = await _db.getFoodLogDatesForMonth(widget.year, widget.month);
    final metrics = await _db.getBodyMetrics();

    if (!mounted) return;
    setState(() {
      _waterGoal = prof.waterGoalMl;
      _habits = habits;
      _habitLogs = logs;
      _sleepYear = sleep;
      _workoutsYear = workouts;
      _waterMonth = water;
      _tasksMonth = tasks;
      _foodDatesMonth = foodDates;
      _metricsCount = metrics.length;
      _loading = false;
    });
  }

  /// Automatically calculates 8 Life Wheel scores (1..10) from REAL SQLite data.
  List<({String label, double score, String explanation})> _computeAutoWheel(int daysPassedInMonth) {
    final denom = math.max(1, daysPassedInMonth);

    // 1. Sleep (avg hours relative to 8h)
    final sleepScore = _sleepYear.isEmpty
        ? 1.0
        : ((_sleepYear.values.fold<double>(0, (s, e) => s + e.estimatedHours) / _sleepYear.length) / 8.0 * 10.0).clamp(1.0, 10.0);

    // 2. Habits (% completion in current month)
    final habitDone = _habitLogs.values.fold<int>(0, (s, set) => s + set.length);
    final habitDenom = math.max(1, _habits.length * denom);
    final habitScore = _habits.isEmpty ? 1.0 : ((habitDone / habitDenom) * 10.0).clamp(1.0, 10.0);

    // 3. Water (days meeting >= 80% of goal)
    final waterHits = _waterMonth.values.where((ml) => ml >= _waterGoal * 0.8).length;
    final waterScore = ((waterHits / denom) * 10.0).clamp(1.0, 10.0);

    // 4. Sport (workouts logged this month vs target 12/month)
    final prefix = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-';
    final monthWorkouts = _workoutsYear.where((w) => w.date.startsWith(prefix)).map((w) => w.date).toSet().length;
    final sportScore = ((monthWorkouts / math.max(1, denom * 0.4)) * 10.0).clamp(1.0, 10.0);

    // 5. Nutrition (days with food logs)
    final foodScore = ((_foodDatesMonth.length / denom) * 10.0).clamp(1.0, 10.0);

    // 6. Tasks (completion ratio)
    final allTasks = _tasksMonth.values.expand((l) => l).toList();
    final taskScore = allTasks.isEmpty
        ? 1.0
        : ((allTasks.where((t) => t.isDone).length / allTasks.length) * 10.0).clamp(1.0, 10.0);

    // 7. Body Metrics (tracked at least 3+ entries = solid tracking)
    final metricsScore = (_metricsCount >= 6 ? 10.0 : (_metricsCount / 6.0 * 10.0)).clamp(1.0, 10.0);

    // 8. Consistency / Rhythm (days in month with ANY activity logged)
    final activeDays = <String>{
      ..._habitLogs.keys.where((k) => (_habitLogs[k]?.isNotEmpty ?? false)),
      ..._waterMonth.keys.where((k) => (_waterMonth[k] ?? 0) > 0),
      ..._foodDatesMonth,
      ..._sleepYear.keys.where((k) => k.startsWith(prefix)),
    };
    final rhythmScore = ((activeDays.length / denom) * 10.0).clamp(1.0, 10.0);

    return [
      (label: _wheelAxes[0], score: sleepScore, explanation: '${_sleepYear.length} дн. сна'),
      (label: _wheelAxes[1], score: habitScore, explanation: '$habitDone отметок'),
      (label: _wheelAxes[2], score: waterScore, explanation: '$waterHits дн. нормы воды'),
      (label: _wheelAxes[3], score: sportScore, explanation: '$monthWorkouts трен. дн.'),
      (label: _wheelAxes[4], score: foodScore, explanation: '${_foodDatesMonth.length} дн. питания'),
      (label: _wheelAxes[5], score: taskScore, explanation: '${allTasks.where((t) => t.isDone).length}/${allTasks.length} задач'),
      (label: _wheelAxes[6], score: metricsScore, explanation: '$_metricsCount замеров'),
      (label: _wheelAxes[7], score: rhythmScore, explanation: '${activeDays.length}/$denom активн. дн.'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final now = DateTime.now();
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final daysPassed = (widget.year == now.year && widget.month == now.month) ? now.day : daysInMonth;

    final totalDone = _habitLogs.values.fold<int>(0, (s, set) => s + set.length);
    final totalGoals = _habits.length * daysInMonth;
    final ratePct = totalGoals > 0 ? ((totalDone / totalGoals) * 100).round() : 0;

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

    final wheel = _computeAutoWheel(daysPassed);
    final wheelAvg = wheel.fold<double>(0, (s, w) => s + w.score) / wheel.length;
    final weakest = wheel.reduce((a, b) => a.score <= b.score ? a : b);

    final narrow = MediaQuery.of(context).size.width < 920;

    return ListView(
      padding: EdgeInsets.fromLTRB(narrow ? 14 : 26, 12, narrow ? 14 : 26, 36),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TalmoPageHeader(
                  title: 'Итоги',
                  subtitle: 'Аналитика, автоматическое Колесо баланса и ваша редактируемая Карта фокуса',
                  infoButton: const InfoIconButton(
                    title: 'Экран «Итоги»',
                    summary: 'Сводит все ваши локальные данные в понятную картину: где вы сильны, а какую сферу стоит подтянуть.',
                    howToUse: [
                      'Колесо баланса теперь рассчитывается АВТОМАТИЧЕСКИ из ваших реальных записей (сон, привычки, вода, спорт, питание, задачи, замеры).',
                      'Карта фокуса полностью редактируется — добавляйте свои ветки и годовые цели кнопкой «+ Цель».',
                      'Внизу отображается сводная карта сна за весь год.',
                    ],
                  ),
                ),

                Row(
                  children: [
                    Expanded(child: TalmoKpiCard(inverted: true, icon: Icons.check_circle_outline, label: 'Отметок за месяц', value: '$totalDone', delta: '$ratePct% выполнения', deltaPositive: ratePct >= 50)),
                    const SizedBox(width: 12),
                    Expanded(child: TalmoKpiCard(icon: Icons.radar, label: 'Индекс баланса', value: '${wheelAvg.toStringAsFixed(1)}/10', delta: 'слабее: ${weakest.label}', deltaPositive: wheelAvg >= 6)),
                    const SizedBox(width: 12),
                    Expanded(child: TalmoKpiCard(icon: Icons.bedtime_outlined, label: 'Дней сна (${widget.year})', value: '${_sleepYear.length}', delta: '${_workoutsYear.length} тренировок', deltaPositive: _sleepYear.isNotEmpty)),
                    const SizedBox(width: 12),
                    Expanded(child: TalmoKpiCard(icon: Icons.star_outline, label: 'Лучший день недели', value: maxPct > 0 ? _weekdays[bestIdx] : '—', delta: '$maxPct% в пике', deltaPositive: maxPct > 0)),
                  ],
                ),
                const SizedBox(height: 16),

                narrow
                    ? Column(children: [
                        _pillBarCard(c, wdPcts, bestIdx),
                        const SizedBox(height: 16),
                        _spheresCard(c, daysInMonth),
                      ])
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 3, child: _pillBarCard(c, wdPcts, bestIdx)),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: _spheresCard(c, daysInMonth)),
                      ]),
                const SizedBox(height: 16),

                // AUTOMATED Life Wheel Radar Chart
                Container(
                  decoration: c.card(radius: 24),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Колесо баланса (авто-расчёт)', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
                          const SizedBox(width: 8),
                          const InfoIconButton(
                            size: 21,
                            title: 'Автоматическое колесо баланса',
                            summary: 'Оценка от 1 до 10 по каждой из 8 сфер считается автоматически из ваших отметок в SQLite — больше не нужно двигать ползунки вручную.',
                            howToUse: [
                              'Отмечайте сон, привычки, воду, тренировки и питание — фигура колеса сама будет выравниваться и расти.',
                              'Фокусируйтесь на сфере с наименьшим баллом, указанной под списком.',
                            ],
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: c.goodSoft, borderRadius: BorderRadius.circular(99)),
                            child: Text('Среднее ${wheelAvg.toStringAsFixed(1)} / 10', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.good)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      narrow
                          ? Column(children: [
                              Center(child: SizedBox(width: 240, height: 240, child: CustomPaint(painter: _RadarPainter(scores: wheel.map((w) => w.score).toList(), labels: _wheelAxes, c: c)))),
                              const SizedBox(height: 14),
                              _buildAutoWheelBars(c, wheel, weakest.label),
                            ])
                          : Row(children: [
                              Expanded(flex: 3, child: _buildAutoWheelBars(c, wheel, weakest.label)),
                              const SizedBox(width: 20),
                              Expanded(flex: 2, child: Center(child: SizedBox(width: 240, height: 240, child: CustomPaint(painter: _RadarPainter(scores: wheel.map((w) => w.score).toList(), labels: _wheelAxes, c: c))))),
                            ]),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // DB-backed Editable Focus Mind Map
                FocusMindMapCard(year: widget.year),
                const SizedBox(height: 16),

                // 365-Day Sleep Regularity Heatmap
                Container(
                  decoration: c.card(radius: 24),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Регулярность сна (${widget.year})', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(53, (w) {
                            final start = DateTime(widget.year, 1, 1);
                            return Column(
                              children: List.generate(7, (r) {
                                final d = start.add(Duration(days: w * 7 + r));
                                if (d.year != widget.year) return const SizedBox(width: 15, height: 15);
                                final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                                final lvl = _sleepYear[key];
                                return Container(
                                  width: 12,
                                  height: 12,
                                  margin: const EdgeInsets.all(1.5),
                                  decoration: BoxDecoration(color: lvl?.color ?? c.emptyTile, borderRadius: BorderRadius.circular(3)),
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

  Widget _buildAutoWheelBars(PlannerColors c, List<({String label, double score, String explanation})> wheel, String weakestLabel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...wheel.map((w) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AnimatedProgressBar(
                label: '${w.label} (${w.explanation})',
                progress: w.score / 10.0,
                valueText: '${w.score.toStringAsFixed(1)} / 10',
                color: w.label == weakestLabel ? c.bad : (w.score >= 7 ? c.good : c.ink),
                height: 8,
              ),
            )),
        const SizedBox(height: 4),
        Text(
          'Зона роста сейчас: «$weakestLabel» — улучшение этой сферы даст максимальный прирост баланса.',
          style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w600, color: c.bad),
        ),
      ],
    );
  }

  Widget _pillBarCard(PlannerColors c, List<int> wdPcts, int bestIdx) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Активность по дням недели', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
          const SizedBox(height: 16),
          SizedBox(
            height: 155,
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
                      width: 28,
                      height: 100,
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(color: c.well, borderRadius: BorderRadius.circular(99)),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: math.max(4, pct.toDouble())),
                        duration: const Duration(milliseconds: 520),
                        curve: Curves.easeOutCubic,
                        builder: (_, val, __) => Container(
                          width: 28,
                          height: val,
                          decoration: BoxDecoration(color: isPeak ? c.good : c.ink, borderRadius: BorderRadius.circular(99)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(_weekdays[i], style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w600)),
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
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Привычки по категориям', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
          const SizedBox(height: 14),
          if (catGoals.isEmpty)
            Text('Нет данных', style: TextStyle(color: c.muted))
          else
            ...catGoals.keys.map((k) {
              final g = catGoals[k]!;
              final d = cats[k] ?? 0;
              final pct = g > 0 ? d / g : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AnimatedProgressBar(label: k, progress: pct, color: pct >= 0.7 ? c.good : c.bad),
              );
            }),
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
    final radius = math.min(size.width, size.height) * 0.34;
    final n = scores.length;

    final webPaint = Paint()
      ..color = c.borderStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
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

      final lPt = Offset(center.dx + (radius + 24) * math.cos(angle), center.dy + (radius + 24) * math.sin(angle));
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: TextStyle(fontSize: 10, color: c.ink2, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(lPt.dx - tp.width / 2, lPt.dy - tp.height / 2));
    }
    poly.close();

    canvas.drawPath(poly, Paint()..color = c.good.withOpacity(0.28)..style = PaintingStyle.fill);
    canvas.drawPath(poly, Paint()..color = c.good..style = PaintingStyle.stroke..strokeWidth = 2.2);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) => true;
}
