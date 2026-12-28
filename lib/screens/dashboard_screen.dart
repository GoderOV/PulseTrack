import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_widgets.dart';

/// 1:1 port of Talmo's Studio / Today dashboard (https://demo.codeandchill.store/talmo/)
/// keeping PulseTrack's live LiquidWaterGlass and BodyMuscleHeatmap widgets.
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
  static const _weekdaysFull = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
  static const _monthsGen = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];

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

  Future<void> _setWater(int next) async {
    final safe = next.clamp(0, 15000);
    await _db.setWaterForDate(_keyOf(_selectedDay), safe);
    setState(() => _waterMl = safe);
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
    final narrow = widget.isVerticalLayout || MediaQuery.of(context).size.width < 940;

    final dayHabitDone = _habitLogs[selKey]?.length ?? 0;
    final dayHabitPct = _habits.isEmpty ? 0.0 : (dayHabitDone / _habits.length);
    final tasksDone = _dayTasks.where((t) => t.isDone).length;
    final taskPct = _dayTasks.isEmpty ? 0.0 : (tasksDone / _dayTasks.length);
    final sleepLvl = _sleepYear[selKey];
    final waterPct = (_waterMl / _waterGoal).clamp(0.0, 1.0);
    final dayWorkouts = _workoutsYear.where((w) => w.date == selKey).toList();
    final overallPct = ((dayHabitPct + taskPct + waterPct + (sleepLvl != null ? 1.0 : 0.0)) / 4 * 100).round();

    final avgSleep = _sleepYear.isEmpty
        ? '—'
        : '${(_sleepYear.values.fold<double>(0, (s, e) => s + e.estimatedHours) / _sleepYear.length).toStringAsFixed(1)} ч';
    final totalPushups = _workoutsYear.where((w) => w.exercise == 'Отжимания').fold<int>(0, (s, w) => s + w.totalReps);
    final totalTonnage = _workoutsYear.fold<double>(0, (s, w) => s + w.tonnage);

    // Muscle heatmap scores from workouts
    double chest = 0, core = 0, arms = 0, legs = 0;
    for (final w in _workoutsYear) {
      final ex = w.exercise.toLowerCase();
      if (ex.contains('отжим') || ex.contains('жим') || ex.contains('брусь')) chest += 0.35;
      if (ex.contains('пресс') || ex.contains('план')) core += 0.35;
      if (ex.contains('подтяг') || ex.contains('тяг') || ex.contains('бицепс')) arms += 0.35;
      if (ex.contains('присед') || ex.contains('бег') || ex.contains('станов')) legs += 0.35;
    }

    final monday = _selectedDay.subtract(Duration(days: (_selectedDay.weekday - 1) % 7));
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));

    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Talmo Page Header with highlighter swipe (.phead__mark)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 16,
                runSpacing: 10,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 2,
                            child: Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: c.mark,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          Text(
                            'Сегодня',
                            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w600, color: c.ink, letterSpacing: -0.9, height: 1.05),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_weekdaysFull[(_selectedDay.weekday - 1) % 7]}, ${_selectedDay.day} ${_monthsGen[_selectedDay.month - 1]} ${_selectedDay.year} · всё под контролем',
                        style: TextStyle(fontSize: 13.5, color: c.muted, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  // Compact status pill (Talmo .wx style)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: c.raised,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: c.border),
                      boxShadow: c.shadow,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(color: c.good, shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        Text('Офлайн · SQLite локально', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.ink)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 1. EXACT TALMO 4-KPI STRIP (.kpis — first card is inverted .kpi--ink!)
            GridView.count(
              crossAxisCount: narrow ? 2 : 4,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: narrow ? 1.5 : 1.9,
              children: [
                _talmoKpi(
                  c: c,
                  inverted: true,
                  icon: Icons.bolt_rounded,
                  label: 'Прогресс дня',
                  value: '$overallPct%',
                  delta: '$dayHabitDone/${_habits.length} привычек',
                  deltaPositive: overallPct >= 50,
                ),
                _talmoKpi(
                  c: c,
                  icon: Icons.bedtime_outlined,
                  label: 'Средний сон (${_selectedDay.year})',
                  value: avgSleep,
                  delta: '${_sleepYear.length} дн.',
                  deltaPositive: true,
                ),
                _talmoKpi(
                  c: c,
                  icon: Icons.water_drop_outlined,
                  label: 'Вода сегодня',
                  value: '$_waterMl мл',
                  delta: 'цель $_waterGoal',
                  deltaPositive: _waterMl >= _waterGoal,
                ),
                _talmoKpi(
                  c: c,
                  icon: Icons.fitness_center,
                  label: 'Отжимания за год',
                  value: '$totalPushups',
                  delta: '${totalTonnage.toStringAsFixed(0)} кг',
                  deltaPositive: true,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 2. BENTO ROW: Left (span 8) Plan + Habits | Right (span 4) Dark .card--ink Water/Quick Sleep
            narrow
                ? Column(
                    children: [
                      _todayPlanCard(c, weekDays, selKey),
                      const SizedBox(height: 16),
                      _darkNextUpCard(c, sleepLvl, waterPct),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 8, child: _todayPlanCard(c, weekDays, selKey)),
                      const SizedBox(width: 16),
                      Expanded(flex: 4, child: _darkNextUpCard(c, sleepLvl, waterPct)),
                    ],
                  ),
            const SizedBox(height: 16),

            // 3. BOTTOM BENTO ROW: Left (span 7) Progress Meters | Right (span 5) Muscle Activity Heatmap
            narrow
                ? Column(
                    children: [
                      _progressSpheresCard(c, dayHabitPct, taskPct, waterPct, sleepLvl),
                      const SizedBox(height: 16),
                      _sportActivityCard(c, dayWorkouts, chest, core, arms, legs),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 7, child: _progressSpheresCard(c, dayHabitPct, taskPct, waterPct, sleepLvl)),
                      const SizedBox(width: 16),
                      Expanded(flex: 5, child: _sportActivityCard(c, dayWorkouts, chest, core, arms, legs)),
                    ],
                  ),
          ],
        ),
      ),
    );

    if (widget.embedded) return content;
    return ListView(padding: const EdgeInsets.fromLTRB(28, 12, 28, 40), children: [content]);
  }

  Widget _talmoKpi({
    required PlannerColors c,
    bool inverted = false,
    required IconData icon,
    required String label,
    required String value,
    required String delta,
    required bool deltaPositive,
  }) {
    final fg = inverted ? c.inkCardText : c.ink;
    final muted = inverted ? c.inkCardMuted : c.muted;
    final dColor = inverted
        ? (deltaPositive ? const Color(0xFF7FC79B) : const Color(0xFFF08A80))
        : (deltaPositive ? c.good : c.bad);
    final dBg = dColor.withOpacity(0.14);

    return Container(
      decoration: c.card(inverted: inverted, radius: 24),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: muted),
              const SizedBox(width: 7),
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: muted))),
            ],
          ),
          Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: fg, letterSpacing: -0.5)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: dBg, borderRadius: BorderRadius.circular(99)),
            child: Text(delta, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: dColor)),
          ),
        ],
      ),
    );
  }

  Widget _todayPlanCard(PlannerColors c, List<DateTime> weekDays, String selKey) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Week strip with 3px bottom utilization meter (Talmo .wk style)
          Row(
            children: weekDays.map((dt) {
              final k = _keyOf(dt);
              final selected = k == selKey;
              final done = _habitLogs[k]?.length ?? 0;
              final pct = _habits.isEmpty ? 0.0 : (done / _habits.length).clamp(0.0, 1.0);
              return Expanded(
                child: GestureDetector(
                  onTap: () => _selectDay(dt),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                    decoration: BoxDecoration(
                      color: selected ? c.pillBg : c.raised,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: selected ? c.pillBg : c.border),
                    ),
                    child: Column(
                      children: [
                        Text(_weekdaysShort[(dt.weekday - 1) % 7], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: selected ? c.pillFg.withOpacity(0.75) : c.muted)),
                        const SizedBox(height: 2),
                        Text('${dt.day}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: selected ? c.pillFg : c.ink)),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 3,
                            backgroundColor: selected ? c.pillFg.withOpacity(0.22) : c.well,
                            color: selected ? c.pillFg : c.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Привычки и дела', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
              TextButton(onPressed: widget.onNavigateToHabits, child: const Text('Все →')),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickTaskCtrl,
                  onSubmitted: (_) => _addQuickTask(),
                  decoration: const InputDecoration(hintText: 'Добавить задачу на выбранный день...', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _addQuickTask, child: const Text('Добавить')),
            ],
          ),
          const SizedBox(height: 12),
          // Habits inline
          ..._habits.map((h) {
            final done = _habitLogs[selKey]?.contains(h.id) ?? false;
            return InkWell(
              onTap: () => _toggleHabit(h.id!),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(color: c.row, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? c.good : Colors.transparent,
                        border: Border.all(color: done ? c.good : c.muted, width: 1.6),
                      ),
                      child: done ? const Icon(Icons.check, size: 11, color: Colors.white) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(h.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, decoration: done ? TextDecoration.lineThrough : null, color: done ? c.muted : c.ink)),
                    ),
                    Text(h.category, style: TextStyle(fontSize: 11.5, color: c.muted)),
                  ],
                ),
              ),
            );
          }),
          // Tasks inline
          ..._dayTasks.map((t) => InkWell(
                onTap: () async {
                  await _db.toggleCalendarTask(t.id!, !t.isDone);
                  final tasks = await _db.getTasksForDate(selKey);
                  setState(() => _dayTasks = tasks);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
                  child: Row(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t.isDone ? c.ink : Colors.transparent,
                          border: Border.all(color: c.ink, width: 1.6),
                        ),
                        child: t.isDone ? Icon(Icons.check, size: 11, color: c.pillFg) : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(t.title, style: TextStyle(fontSize: 13, decoration: t.isDone ? TextDecoration.lineThrough : null, color: t.isDone ? c.muted : c.ink)),
                      ),
                      Text('Задача', style: TextStyle(fontSize: 11, color: c.muted)),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }

  /// Exact Talmo dark .card--ink spotlight card containing LiquidWaterGlass & quick Sleep.
  Widget _darkNextUpCard(PlannerColors c, SleepLevel? sleepLvl, double waterPct) {
    return Container(
      decoration: c.card(inverted: true, radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('БАЛАНС ДНЯ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: c.inkCardMuted)),
          const SizedBox(height: 12),
          Row(
            children: [
              LiquidWaterGlass(
                progress: waterPct,
                width: 68,
                height: 98,
                waterColor: const Color(0xFF7DA2C8),
                glassBorderColor: c.inkCardMuted,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$_waterMl мл', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: c.inkCardText)),
                    Text('из $_waterGoal мл воды', style: TextStyle(fontSize: 12, color: c.inkCardMuted)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.inkCardFill,
                            foregroundColor: c.inkCard,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          onPressed: () => _setWater(_waterMl + 250),
                          child: const Text('+250 мл', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.inkCardText,
                            side: BorderSide(color: c.inkCardTrack),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: () => _setWater(_waterMl - 250),
                          child: const Text('-250', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: 28, color: c.inkCardTrack),
          Text('СОН ЗА ДЕНЬ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: c.inkCardMuted)),
          const SizedBox(height: 8),
          Text(sleepLvl?.subtitle ?? 'Ещё не отмечен', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.inkCardText)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: SleepLevel.values.map((lvl) {
              final active = sleepLvl == lvl;
              return InkWell(
                onTap: () => _setSleepQuick(lvl),
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: active ? lvl.color.withOpacity(0.26) : c.inkCardTrack.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: active ? lvl.color : Colors.transparent),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 7, height: 7, decoration: BoxDecoration(color: lvl.color, shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      Text(lvl.title.split(' ').first, style: TextStyle(fontSize: 11, color: c.inkCardText)),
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

  Widget _progressSpheresCard(PlannerColors c, double habitPct, double taskPct, double waterPct, SleepLevel? sleepLvl) {
    final sleepPct = sleepLvl != null ? (sleepLvl.estimatedHours / 8.0).clamp(0.0, 1.0) : 0.0;
    Widget row(String name, double pct) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink)),
                  Text('${(pct * 100).round()}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: pct.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: c.well,
                  color: pct >= 0.7 ? c.good : c.ink,
                ),
              ),
            ],
          ),
        );

    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Прогресс по сферам', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 14),
          row('Привычки', habitPct),
          row('Задачи дня', taskPct),
          row('Водный баланс', waterPct),
          row('Качество сна', sleepPct),
        ],
      ),
    );
  }

  Widget _sportActivityCard(PlannerColors c, List<WorkoutEntry> dayWorkouts, double chest, double core, double arms, double legs) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Активность мышц', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                const SizedBox(height: 6),
                Text('За ${_selectedDay.year} год записано тренировок: ${_workoutsYear.length}', style: TextStyle(fontSize: 12.5, color: c.muted)),
                const SizedBox(height: 12),
                if (dayWorkouts.isEmpty)
                  Text('Сегодня тренировок пока нет', style: TextStyle(fontSize: 12, color: c.muted))
                else
                  ...dayWorkouts.take(3).map((w) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• ${w.exercise} ${w.sets}×${w.reps}', style: TextStyle(fontSize: 12.5, color: c.ink)),
                      )),
                const SizedBox(height: 10),
                if (widget.onNavigateToWorkouts != null)
                  OutlinedButton(onPressed: widget.onNavigateToWorkouts, child: const Text('Открыть спорт →')),
              ],
            ),
          ),
          const SizedBox(width: 12),
          BodyMuscleHeatmap(chestScore: chest, coreScore: core, armsScore: arms, legsScore: legs, height: 150),
        ],
      ),
    );
  }
}
