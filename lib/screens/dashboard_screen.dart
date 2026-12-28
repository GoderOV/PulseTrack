import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';

class DashboardScreen extends StatefulWidget {
  final int year;
  final int month;
  final bool isVerticalLayout;
  final VoidCallback onNavigateToHabits;
  final bool embedded;

  const DashboardScreen({
    super.key,
    required this.year,
    required this.month,
    required this.isVerticalLayout,
    required this.onNavigateToHabits,
    this.embedded = false,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _db = DbHelper.instance;
  bool _loading = true;

  List<Habit> _habits = [];
  Map<String, Set<int>> _habitLogs = {};
  Map<String, SleepLevel> _sleepYear = {};
  List<WorkoutEntry> _workoutsYear = [];
  int _waterToday = 0;
  static const int _waterGoal = 2500;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year || oldWidget.month != widget.month) _load();
  }

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final habits = await _db.getHabits();
    final habitLogs = await _db.getHabitLogsForMonth(widget.year, widget.month);
    final sleepYear = await _db.getSleepForYear(widget.year);
    final workoutsYear = await _db.getWorkouts(year: widget.year);
    final waterToday = await _db.getWaterForDate(_todayKey());
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _habitLogs = habitLogs;
      _sleepYear = sleepYear;
      _workoutsYear = workoutsYear;
      _waterToday = waterToday;
      _loading = false;
    });
  }

  Future<void> _addWater(int delta) async {
    final next = (_waterToday + delta).clamp(0, 15000);
    await _db.setWaterForDate(_todayKey(), next);
    setState(() => _waterToday = next);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final totalGoals = _habits.length * daysInMonth;
    int completed = 0;

    final perHabit = _habits.map((h) {
      int count = 0;
      for (int d = 1; d <= daysInMonth; d++) {
        final key = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        if (_habitLogs[key]?.contains(h.id) ?? false) {
          count++;
          completed++;
        }
      }
      final pct = daysInMonth > 0 ? (count / daysInMonth) * 100 : 0.0;
      return (habit: h, count: count, pct: pct);
    }).toList();

    final overallPct = totalGoals > 0 ? (completed / totalGoals) * 100 : 0.0;
    final left = (totalGoals - completed).clamp(0, totalGoals);

    final weekRanges = [(1, 7), (8, 14), (15, 21), (22, 28), (29, daysInMonth)];
    final weeklyBars = <ChartBarItem>[];
    for (int i = 0; i < weekRanges.length; i++) {
      final (start, end) = weekRanges[i];
      if (start > daysInMonth) {
        weeklyBars.add(ChartBarItem('Нед ${i + 1}', 0));
        continue;
      }
      final maxW = (end - start + 1) * _habits.length;
      int doneW = 0;
      for (int d = start; d <= end; d++) {
        final key = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        doneW += _habitLogs[key]?.length ?? 0;
      }
      final pct = maxW > 0 ? (doneW / maxW) * 100 : 0.0;
      weeklyBars.add(ChartBarItem('Нед ${i + 1}', pct));
    }

    final avgSleep = _sleepYear.isEmpty
        ? '—'
        : '~${(_sleepYear.values.fold<double>(0, (s, e) => s + e.estimatedHours) / _sleepYear.length).toStringAsFixed(1)} ч';

    final pushups = _workoutsYear.where((w) => w.exercise == 'Отжимания').fold<int>(0, (s, w) => s + w.totalReps);
    final totalTonnage = _workoutsYear.fold<double>(0, (s, w) => s + w.tonnage);

    final kpiCards = [
      _KpiCard(
        title: 'Привычки за месяц',
        badge: '${overallPct.toStringAsFixed(0)}%',
        value: '$completed / $totalGoals',
        progress: overallPct / 100,
        subtitle: 'Осталось $left отметок',
        highlight: true,
      ),
      _WaterCard(waterMl: _waterToday, goalMl: _waterGoal, onDelta: _addWater),
      _KpiCard(title: 'Средний сон (${widget.year})', badge: avgSleep, value: '${_sleepYear.length} дней', subtitle: 'Отмечено в годовом трекере'),
      _KpiCard(title: 'Отжимания (${widget.year})', badge: '${totalTonnage.toStringAsFixed(0)} кг', value: '$pushups повт.', subtitle: 'Всего тренировок: ${_workoutsYear.length}'),
    ];

    final topHabits = [...perHabit]..sort((a, b) => b.pct.compareTo(a.pct));

    final content = Column(
      children: [
        LayoutBuilder(builder: (context, constraints) {
          final cols = widget.isVerticalLayout || constraints.maxWidth < 700 ? (constraints.maxWidth < 450 ? 1 : 2) : 4;
          return GridView.count(
            crossAxisCount: cols,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: cols == 1 ? 2.4 : 1.45,
            children: kpiCards,
          );
        }),
        const SizedBox(height: 18),
        _AdaptiveTwoColumn(
          vertical: widget.isVerticalLayout,
          left: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Прогресс по неделям', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const Text('Процент выполнения привычек', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(height: 14),
                  SimpleBarChart(items: weeklyBars, maxVal: 100, suffix: '%'),
                ],
              ),
            ),
          ),
          right: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Общий прогресс месяца', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      DonutProgressChart(percent: overallPct),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StatPill(label: 'Всего целей', value: '$totalGoals'),
                          const SizedBox(height: 8),
                          _StatPill(label: 'Выполнено', value: '$completed', color: AppColors.accentBlue),
                          const SizedBox(height: 8),
                          _StatPill(label: 'Осталось', value: '$left'),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _AdaptiveTwoColumn(
          vertical: widget.isVerticalLayout,
          left: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Строчные индикаторы', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      TextButton(onPressed: widget.onNavigateToHabits, child: const Text('Матрица →')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (perHabit.isEmpty)
                    const Text('Привычек пока нет', style: TextStyle(color: AppColors.textSecondary))
                  else
                    ...perHabit.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Expanded(flex: 3, child: Text(item.habit.name, overflow: TextOverflow.ellipsis)),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 4,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: item.pct / 100,
                                    minHeight: 8,
                                    backgroundColor: AppColors.bgDeep,
                                    color: AppColors.accentBlue,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 68,
                                child: Text('${item.count}/$daysInMonth (${item.pct.toStringAsFixed(0)}%)',
                                    textAlign: TextAlign.right, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                              ),
                            ],
                          ),
                        )),
                ],
              ),
            ),
          ),
          right: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Топ привычек', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  ...topHabits.take(6).toList().asMap().entries.map((e) {
                    final idx = e.key + 1;
                    final item = e.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(color: AppColors.bgElevated, borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: AppColors.accentBlue.withOpacity(0.18),
                            child: Text('$idx', style: const TextStyle(fontSize: 11, color: AppColors.accentBlue, fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(item.habit.name, overflow: TextOverflow.ellipsis)),
                          Text('${item.pct.toStringAsFixed(0)}%',
                              style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
      ],
    );
    if (widget.embedded) return content;
    return ListView(padding: const EdgeInsets.all(20), children: [content]);
  }
}

class _AdaptiveTwoColumn extends StatelessWidget {
  final bool vertical;
  final Widget left;
  final Widget right;
  const _AdaptiveTwoColumn({required this.vertical, required this.left, required this.right});

  @override
  Widget build(BuildContext context) {
    final narrow = vertical || MediaQuery.of(context).size.width < 880;
    if (narrow) {
      return Column(children: [left, const SizedBox(height: 14), right]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(flex: 3, child: left), const SizedBox(width: 14), Expanded(flex: 2, child: right)],
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String badge;
  final String value;
  final String subtitle;
  final double? progress;
  final bool highlight;

  const _KpiCard({required this.title, required this.badge, required this.value, required this.subtitle, this.progress, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: highlight ? AppColors.bgElevated : AppColors.bgSurface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Text(title, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.accentBlue.withOpacity(0.16), borderRadius: BorderRadius.circular(99)),
                  child: Text(badge, style: const TextStyle(color: AppColors.accentBlue, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            if (progress != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: progress!.clamp(0.0, 1.0), minHeight: 7, backgroundColor: AppColors.bgDeep, color: AppColors.accentGreen),
              )
            else
              Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

class _WaterCard extends StatelessWidget {
  final int waterMl;
  final int goalMl;
  final Future<void> Function(int) onDelta;
  const _WaterCard({required this.waterMl, required this.goalMl, required this.onDelta});

  @override
  Widget build(BuildContext context) {
    final pct = ((waterMl / goalMl) * 100).clamp(0, 100).round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Вода сегодня', style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.accentBlue.withOpacity(0.16), borderRadius: BorderRadius.circular(99)),
                  child: Text('$pct%', style: const TextStyle(color: AppColors.accentBlue, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            Text('$waterMl / $goalMl мл', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(label: const Text('+250'), onPressed: () => onDelta(250)),
                ActionChip(label: const Text('+500'), onPressed: () => onDelta(500)),
                ActionChip(label: const Text('-250'), onPressed: () => onDelta(-250)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _StatPill({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: AppColors.bgElevated, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color ?? AppColors.textPrimary)),
        ],
      ),
    );
  }
}
