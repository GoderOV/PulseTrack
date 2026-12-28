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
  static const int _waterGoal = 2000;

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

  Future<void> _setWater(int next) async {
    final safe = next.clamp(0, 15000);
    await _db.setWaterForDate(_todayKey(), safe);
    setState(() => _waterToday = safe);
  }

  Widget _buildPlannerHeroCard(double overallPct, int completed, int totalGoals, String avgSleep, int pushups) {
    final now = DateTime.now();
    const monthsGen = [
      'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
      'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'
    ];
    const weekdaysFull = [
      'Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'
    ];
    final dateBadge = '${now.day} ${monthsGen[now.month - 1]}';
    final dayTitle = weekdaysFull[(now.weekday - 1) % 7];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppColors.glassCard(),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 16,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.pillActiveBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  dateBadge,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.pillActiveFg),
                ),
              ),
              const SizedBox(height: 8),
              Text(dayTitle, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.6)),
              const SizedBox(height: 4),
              Text(
                'Сон: $avgSleep · Привычки: $completed/$totalGoals · Отжимания: $pushups',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ],
          ),
          DonutProgressChart(percent: overallPct, size: 116),
        ],
      ),
    );
  }

  Widget _buildWaterDropletsCard() {
    const totalDroplets = 8;
    final filledCount = (_waterToday / 250).floor().clamp(0, totalDroplets);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppColors.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Вода сегодня', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              Text('$_waterToday / $_waterGoal мл', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(totalDroplets, (i) {
              final active = i < filledCount;
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _setWater((i + 1) * 250),
                child: Icon(
                  active ? Icons.water_drop : Icons.water_drop_outlined,
                  size: 26,
                  color: active ? AppColors.skyBlue : AppColors.textSecondary.withOpacity(0.45),
                ),
              );
            }),
          ),
        ],
      ),
    );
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
        weeklyBars.add(ChartBarItem('Нед ${i + 1}', 0, color: AppColors.coral));
        continue;
      }
      final maxW = (end - start + 1) * _habits.length;
      int doneW = 0;
      for (int d = start; d <= end; d++) {
        final key = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        doneW += _habitLogs[key]?.length ?? 0;
      }
      final pct = maxW > 0 ? (doneW / maxW) * 100 : 0.0;
      weeklyBars.add(ChartBarItem('Нед ${i + 1}', pct, color: pct >= 70 ? AppColors.olive : AppColors.coral));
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
      ),
      _KpiCard(
        title: 'Средний сон (${widget.year})',
        badge: avgSleep,
        value: '${_sleepYear.length} дней',
        subtitle: 'Отмечено в годовом трекере',
      ),
      _KpiCard(
        title: 'Отжимания (${widget.year})',
        badge: '${totalTonnage.toStringAsFixed(0)} кг',
        value: '$pushups повт.',
        subtitle: 'Всего тренировок: ${_workoutsYear.length}',
      ),
    ];

    final topHabits = [...perHabit]..sort((a, b) => b.pct.compareTo(a.pct));

    final content = Column(
      children: [
        _buildPlannerHeroCard(overallPct, completed, totalGoals, avgSleep, pushups),
        const SizedBox(height: 14),
        _buildWaterDropletsCard(),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, constraints) {
          final cols = widget.isVerticalLayout || constraints.maxWidth < 680 ? 1 : 3;
          return GridView.count(
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: cols == 1 ? 3.0 : 1.7,
            children: kpiCards,
          );
        }),
        const SizedBox(height: 16),
        _AdaptiveTwoColumn(
          vertical: widget.isVerticalLayout,
          left: Container(
            decoration: AppColors.glassCard(),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Прогресс по неделям', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                Text('Процент выполнения привычек', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                const SizedBox(height: 14),
                SimpleBarChart(items: weeklyBars, maxVal: 100, suffix: '%'),
              ],
            ),
          ),
          right: Container(
            decoration: AppColors.glassCard(),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('По сферам', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    TextButton(onPressed: widget.onNavigateToHabits, child: const Text('Матрица →')),
                  ],
                ),
                const SizedBox(height: 8),
                if (topHabits.isEmpty)
                  Text('Привычек пока нет', style: TextStyle(color: AppColors.textSecondary))
                else
                  ...topHabits.take(5).map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Expanded(flex: 3, child: Text(item.habit.name, overflow: TextOverflow.ellipsis)),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: item.pct / 100,
                                  minHeight: 7,
                                  backgroundColor: AppColors.bgElevated,
                                  color: item.pct >= 70 ? AppColors.olive : AppColors.coral,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 42,
                              child: Text('${item.pct.toStringAsFixed(0)}%',
                                  textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                            ),
                          ],
                        ),
                      )),
              ],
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

  const _KpiCard({required this.title, required this.badge, required this.value, required this.subtitle, this.progress});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppColors.glassCard(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(title, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.bgElevated, borderRadius: BorderRadius.circular(99)),
                child: Text(badge, style: TextStyle(color: AppColors.textPrimary, fontSize: 11, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          if (progress != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.bgElevated,
                color: AppColors.olive,
              ),
            )
          else
            Text(subtitle, style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
        ],
      ),
    );
  }
}
