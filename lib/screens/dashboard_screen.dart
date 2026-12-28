import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_widgets.dart';

/// 1:1 port of the "Сегодня" Bento Dashboard from @10019.8 Planner Reel.
class DashboardScreen extends StatefulWidget {
  final int year;
  final int month;
  final bool isVerticalLayout;
  final VoidCallback onNavigateToHabits;
  final VoidCallback? onNavigateToSleep;
  final VoidCallback? onNavigateToWorkouts;
  final VoidCallback? onNavigateToCalendar;
  final bool embedded;

  const DashboardScreen({
    super.key,
    required this.year,
    required this.month,
    required this.isVerticalLayout,
    required this.onNavigateToHabits,
    this.onNavigateToSleep,
    this.onNavigateToWorkouts,
    this.onNavigateToCalendar,
    this.embedded = false,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _db = DbHelper.instance;
  final _quickTaskCtrl = TextEditingController();
  bool _loading = true;

  DateTime _selectedDay = DateTime.now();
  List<Habit> _habits = [];
  Map<String, Set<int>> _habitLogs = {};
  Map<String, SleepLevel> _sleepYear = {};
  List<WorkoutEntry> _workoutsYear = [];
  List<CalendarTask> _dayTasks = [];
  int _waterMl = 0;

  static const int _waterGoal = 2000;
  static const _weekdaysShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
  static const _weekdaysFull = [
    'Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'
  ];
  static const _monthsGen = [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'
  ];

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

  String _keyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() => _loading = true);
    final selKey = _keyOf(_selectedDay);
    final habits = await _db.getHabits();
    final habitLogs = await _db.getHabitLogsForMonth(_selectedDay.year, _selectedDay.month);
    final sleepYear = await _db.getSleepForYear(_selectedDay.year);
    final workoutsYear = await _db.getWorkouts(year: _selectedDay.year);
    final water = await _db.getWaterForDate(selKey);
    final tasks = await _db.getTasksForDate(selKey);
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _habitLogs = habitLogs;
      _sleepYear = sleepYear;
      _workoutsYear = workoutsYear;
      _waterMl = water;
      _dayTasks = tasks;
      _loading = false;
    });
  }

  Future<void> _selectDay(DateTime dt) async {
    setState(() => _selectedDay = dt);
    await _load();
  }

  Future<void> _toggleHabit(int habitId) async {
    final key = _keyOf(_selectedDay);
    final checked = _habitLogs[key]?.contains(habitId) ?? false;
    await _db.toggleHabitLog(key, habitId, !checked);
    setState(() {
      final set = _habitLogs.putIfAbsent(key, () => <int>{});
      if (checked) {
        set.remove(habitId);
      } else {
        set.add(habitId);
      }
    });
  }

  Future<void> _addQuickTask() async {
    final text = _quickTaskCtrl.text.trim();
    if (text.isEmpty) return;
    await _db.addCalendarTask(CalendarTask(date: _keyOf(_selectedDay), title: text));
    _quickTaskCtrl.clear();
    final tasks = await _db.getTasksForDate(_keyOf(_selectedDay));
    setState(() => _dayTasks = tasks);
  }

  Future<void> _setSleepQuick(SleepLevel level) async {
    final key = _keyOf(_selectedDay);
    await _db.setSleepDay(key, level);
    setState(() => _sleepYear[key] = level);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final selKey = _keyOf(_selectedDay);

    final dayHabitDone = _habitLogs[selKey]?.length ?? 0;
    final dayHabitPct = _habits.isEmpty ? 0.0 : (dayHabitDone / _habits.length);

    final tasksDone = _dayTasks.where((t) => t.isDone).length;
    final taskPct = _dayTasks.isEmpty ? 0.0 : (tasksDone / _dayTasks.length);

    final dayWorkouts = _workoutsYear.where((w) => w.date == selKey).toList();
    final sportPct = dayWorkouts.isNotEmpty ? 1.0 : 0.0;

    final sleepLvl = _sleepYear[selKey];
    final sleepPct = sleepLvl != null ? (sleepLvl.estimatedHours / 8.0).clamp(0.0, 1.0) : 0.0;
    final waterPct = (_waterMl / _waterGoal).clamp(0.0, 1.0);

    // Overall daily score ring (combines habits, tasks, sport, sleep/water)
    final overallPct = ((dayHabitPct + taskPct + sportPct + (sleepPct + waterPct) / 2) / 4 * 100).clamp(0.0, 100.0);

    final monday = _selectedDay.subtract(Duration(days: (_selectedDay.weekday - 1) % 7));
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));

    final narrow = widget.isVerticalLayout || MediaQuery.of(context).size.width < 880;

    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. HERO SUMMARY CARD
            Container(
              decoration: c.card(radius: 18),
              padding: const EdgeInsets.all(22),
              child: narrow
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _heroLeft(c, sleepLvl),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _MiniRing(percent: overallPct / 100, size: 96, ink: c.ink, track: c.surfaceAlt, accent: PlannerColors.coral, label: '${overallPct.round()}%'),
                            const SizedBox(width: 16),
                            Expanded(child: _heroBars(c, dayHabitPct, taskPct, sportPct, waterPct)),
                          ],
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(flex: 4, child: _heroLeft(c, sleepLvl)),
                        const SizedBox(width: 18),
                        _MiniRing(percent: overallPct / 100, size: 108, ink: c.ink, track: c.surfaceAlt, accent: PlannerColors.coral, label: '${overallPct.round()}%'),
                        const SizedBox(width: 28),
                        Expanded(flex: 4, child: _heroBars(c, dayHabitPct, taskPct, sportPct, waterPct)),
                      ],
                    ),
            ),
            const SizedBox(height: 14),

            // 2. 7-DAY WEEKLY STRIP WITH MINI PROGRESS RINGS
            Container(
              decoration: c.card(radius: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${weekDays.first.day} ${_monthsGen[weekDays.first.month - 1]} – ${weekDays.last.day} ${_monthsGen[weekDays.last.month - 1]}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink),
                      ),
                      Row(
                        children: [
                          _circleIconBtn(c, Icons.chevron_left, () => _selectDay(_selectedDay.subtract(const Duration(days: 7)))),
                          const SizedBox(width: 6),
                          _circleIconBtn(c, Icons.chevron_right, () => _selectDay(_selectedDay.add(const Duration(days: 7)))),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: weekDays.map((dt) {
                      final k = _keyOf(dt);
                      final isSelected = k == selKey;
                      final doneCount = _habitLogs[k]?.length ?? 0;
                      final pct = _habits.isEmpty ? 0.0 : (doneCount / _habits.length).clamp(0.0, 1.0);
                      final hasSleep = _sleepYear.containsKey(k);
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => _selectDay(dt),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? c.pillBg : c.surfaceAlt.withOpacity(0.55),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  _weekdaysShort[(dt.weekday - 1) % 7],
                                  style: TextStyle(fontSize: 11, color: isSelected ? c.pillFg.withOpacity(0.75) : c.muted),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${dt.day}',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: isSelected ? c.pillFg : c.ink),
                                ),
                                const SizedBox(height: 6),
                                _MiniRing(
                                  percent: hasSleep ? math.max(pct, 0.25) : pct,
                                  size: 28,
                                  stroke: 3,
                                  ink: isSelected ? c.pillFg : PlannerColors.olive,
                                  track: isSelected ? c.pillFg.withOpacity(0.22) : c.border,
                                  accent: isSelected ? PlannerColors.coral : PlannerColors.olive,
                                  label: '',
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3. UPPER 3-COLUMN BENTO GRID: Дела / Спорт / Сон
            _threeColRow(
              narrow: narrow,
              a: _buildTasksCard(c, taskPct),
              b: _buildSportCard(c, dayWorkouts, sportPct),
              d: _buildSleepQuickCard(c, sleepLvl, sleepPct),
            ),
            const SizedBox(height: 14),

            // 4. LOWER 2-COLUMN BENTO GRID: Трекер привычек / Вода (8 капелек)
            narrow
                ? Column(
                    children: [
                      _buildHabitsTodayCard(c, dayHabitPct),
                      const SizedBox(height: 14),
                      _buildWaterDropletsCard(c),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: _buildHabitsTodayCard(c, dayHabitPct)),
                      const SizedBox(width: 14),
                      Expanded(flex: 2, child: _buildWaterDropletsCard(c)),
                    ],
                  ),
          ],
        ),
      ),
    );

    if (widget.embedded) return content;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 90), children: [content]);
  }

  Widget _heroLeft(PlannerColors c, SleepLevel? sleepLvl) {
    final badge = '${_selectedDay.day} ${_monthsGen[_selectedDay.month - 1]}';
    final dayTitle = _weekdaysFull[(_selectedDay.weekday - 1) % 7];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: c.pillBg, borderRadius: BorderRadius.circular(99)),
          child: Text(badge, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.pillFg)),
        ),
        const SizedBox(height: 8),
        Text(dayTitle, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600, color: c.ink, letterSpacing: -0.8)),
        const SizedBox(height: 4),
        Text(
          'Сон: ${sleepLvl?.subtitle ?? 'не отмечен'} · Вода: $_waterMl мл',
          style: TextStyle(fontSize: 13, color: c.muted),
        ),
      ],
    );
  }

  Widget _heroBars(PlannerColors c, double habitPct, double taskPct, double sportPct, double waterPct) {
    Widget bar(String label, double pct, Color col) => Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            children: [
              SizedBox(width: 72, child: Text(label, style: TextStyle(fontSize: 11.5, color: c.muted))),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: pct.clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: c.surfaceAlt,
                    color: col,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 34,
                child: Text('${(pct * 100).round()}%', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.ink)),
              ),
            ],
          ),
        );

    return Column(
      children: [
        bar('Дела', taskPct, PlannerColors.coral),
        bar('Привычки', habitPct, PlannerColors.olive),
        bar('Спорт', sportPct, PlannerColors.indigo),
        bar('Вода', waterPct, PlannerColors.sky),
      ],
    );
  }

  Widget _buildTasksCard(PlannerColors c, double pct) {
    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Дела', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink)),
              Text('${(pct * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: PlannerColors.coral)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: pct, minHeight: 5, backgroundColor: c.surfaceAlt, color: PlannerColors.coral),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickTaskCtrl,
                  onSubmitted: (_) => _addQuickTask(),
                  style: TextStyle(fontSize: 12.5, color: c.ink),
                  decoration: InputDecoration(
                    hintText: 'Добавить дело...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _circleIconBtn(c, Icons.add, _addQuickTask, filled: true),
            ],
          ),
          const SizedBox(height: 10),
          if (_dayTasks.isEmpty)
            Text('На этот день задач нет', style: TextStyle(fontSize: 12, color: c.muted))
          else
            ..._dayTasks.take(5).map((t) => InkWell(
                  onTap: () async {
                    await _db.toggleCalendarTask(t.id!, !t.isDone);
                    final tasks = await _db.getTasksForDate(_keyOf(_selectedDay));
                    setState(() => _dayTasks = tasks);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: t.isDone ? PlannerColors.olive : Colors.transparent,
                            border: Border.all(color: t.isDone ? PlannerColors.olive : PlannerColors.coral, width: 1.6),
                          ),
                          child: t.isDone ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t.title,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              decoration: t.isDone ? TextDecoration.lineThrough : null,
                              color: t.isDone ? c.muted : c.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildSportCard(PlannerColors c, List<WorkoutEntry> dayWorkouts, double pct) {
    final totalYearPushups = _workoutsYear.where((w) => w.exercise == 'Отжимания').fold<int>(0, (s, w) => s + w.totalReps);
    double chest = 0, core = 0, arms = 0, legs = 0;
    for (final w in _workoutsYear) {
      final ex = w.exercise.toLowerCase();
      if (ex.contains('отжим') || ex.contains('жим') || ex.contains('брусь')) chest += 0.35;
      if (ex.contains('пресс') || ex.contains('план')) core += 0.35;
      if (ex.contains('подтяг') || ex.contains('тяг') || ex.contains('бицепс')) arms += 0.35;
      if (ex.contains('присед') || ex.contains('бег') || ex.contains('станов')) legs += 0.35;
    }

    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Спорт', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink)),
                    Text('${(pct * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: PlannerColors.olive)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: pct, minHeight: 5, backgroundColor: c.surfaceAlt, color: PlannerColors.olive),
                ),
                const SizedBox(height: 10),
                Text('Отжимания за год: $totalYearPushups', style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 6),
                if (dayWorkouts.isEmpty)
                  Text('Тренировка за день не записана', style: TextStyle(fontSize: 12, color: c.muted))
                else
                  ...dayWorkouts.take(3).map((w) => Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle, size: 15, color: PlannerColors.olive),
                            const SizedBox(width: 6),
                            Expanded(child: Text('${w.exercise} ${w.sets}×${w.reps}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.ink))),
                          ],
                        ),
                      )),
                const SizedBox(height: 4),
                if (widget.onNavigateToWorkouts != null)
                  TextButton(onPressed: widget.onNavigateToWorkouts, child: const Text('Журнал →')),
              ],
            ),
          ),
          const SizedBox(width: 10),
          BodyMuscleHeatmap(
            chestScore: chest,
            coreScore: core,
            armsScore: arms,
            legsScore: legs,
            height: 126,
          ),
        ],
      ),
    );
  }

  Widget _buildSleepQuickCard(PlannerColors c, SleepLevel? sleepLvl, double pct) {
    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Сон', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: c.pillBg, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  sleepLvl != null ? '${sleepLvl.estimatedHours.round()} ч' : '—',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.pillFg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: pct, minHeight: 5, backgroundColor: c.surfaceAlt, color: sleepLvl?.color ?? c.border),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: SleepLevel.values.map((lvl) {
              final active = sleepLvl == lvl;
              return GestureDetector(
                onTap: () => _setSleepQuick(lvl),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: active ? lvl.color.withOpacity(0.22) : c.surfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: active ? lvl.color : c.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(color: lvl.color, shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      Text(lvl.title.split(' ').first, style: TextStyle(fontSize: 11, color: c.ink, fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildHabitsTodayCard(PlannerColors c, double pct) {
    final selKey = _keyOf(_selectedDay);
    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Трекер привычек', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink)),
              TextButton(onPressed: widget.onNavigateToHabits, child: const Text('Все →')),
            ],
          ),
          if (_habits.isEmpty)
            Text('Добавьте привычки во вкладке «Привычки»', style: TextStyle(fontSize: 12, color: c.muted))
          else
            ..._habits.map((h) {
              final done = _habitLogs[selKey]?.contains(h.id) ?? false;
              return InkWell(
                onTap: () => _toggleHabit(h.id!),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 19,
                        height: 19,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done ? PlannerColors.olive : Colors.transparent,
                          border: Border.all(color: done ? PlannerColors.olive : c.muted, width: 1.5),
                        ),
                        child: done ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          h.name,
                          style: TextStyle(
                            fontSize: 13,
                            decoration: done ? TextDecoration.lineThrough : null,
                            color: done ? c.muted : c.ink,
                          ),
                        ),
                      ),
                      Text(h.category, style: TextStyle(fontSize: 11, color: c.muted)),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildWaterDropletsCard(PlannerColors c) {
    const totalDroplets = 8;
    final filledCount = (_waterMl / 250).floor().clamp(0, totalDroplets);
    final pct = (_waterMl / _waterGoal).clamp(0.0, 1.0);
    return Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          LiquidWaterGlass(
            progress: pct,
            width: 72,
            height: 102,
            waterColor: PlannerColors.sky,
            glassBorderColor: c.muted,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Вода', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink)),
                    Text('$_waterMl / $_waterGoal мл', style: TextStyle(fontSize: 12, color: c.muted)),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(totalDroplets, (i) {
                    final active = i < filledCount;
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        final next = (i + 1) * 250;
                        await _db.setWaterForDate(_keyOf(_selectedDay), next);
                        setState(() => _waterMl = next);
                      },
                      child: Icon(
                        active ? Icons.water_drop : Icons.water_drop_outlined,
                        size: 24,
                        color: active ? PlannerColors.sky : c.muted.withOpacity(0.42),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final next = (_waterMl + 250).clamp(0, 15000);
                        await _db.setWaterForDate(_keyOf(_selectedDay), next);
                        setState(() => _waterMl = next);
                      },
                      child: const Text('+250 мл'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        final next = (_waterMl - 250).clamp(0, 15000);
                        await _db.setWaterForDate(_keyOf(_selectedDay), next);
                        setState(() => _waterMl = next);
                      },
                      child: const Text('-250'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _threeColRow({required bool narrow, required Widget a, required Widget b, required Widget d}) {
    if (narrow) {
      return Column(children: [a, const SizedBox(height: 12), b, const SizedBox(height: 12), d]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 14),
        Expanded(child: b),
        const SizedBox(width: 14),
        Expanded(child: d),
      ],
    );
  }

  Widget _circleIconBtn(PlannerColors c, IconData icon, VoidCallback onTap, {bool filled = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: filled ? c.pillBg : c.surfaceAlt,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 16, color: filled ? c.pillFg : c.ink),
      ),
    );
  }
}

class _MiniRing extends StatelessWidget {
  final double percent;
  final double size;
  final double stroke;
  final Color ink;
  final Color track;
  final Color accent;
  final String label;

  const _MiniRing({
    required this.percent,
    required this.size,
    this.stroke = 9,
    required this.ink,
    required this.track,
    required this.accent,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _RingPainter(percent.clamp(0.0, 1.0), stroke, ink, track, accent),
          ),
          if (label.isNotEmpty)
            Text(label, style: TextStyle(fontSize: size * 0.23, fontWeight: FontWeight.w700, color: ink)),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double pct;
  final double stroke;
  final Color ink;
  final Color track;
  final Color accent;

  _RingPainter(this.pct, this.stroke, this.ink, this.track, this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (pct > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        pct * math.pi * 2,
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => oldDelegate.pct != pct || oldDelegate.accent != accent;
}
