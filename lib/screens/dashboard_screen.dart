import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../services/health_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/info_button.dart';
import '../widgets/liquid_widgets.dart';
import '../widgets/talmo_ui.dart';

class DashboardScreen extends StatefulWidget {
  final int year;
  final int month;
  final bool isVerticalLayout;
  final VoidCallback onNavigateToHabits;
  final VoidCallback onNavigateToSleep;
  final VoidCallback onNavigateToWorkouts;
  final VoidCallback onNavigateToCalendar;
  final VoidCallback onNavigateToNutrition;

  const DashboardScreen({
    super.key,
    required this.year,
    required this.month,
    required this.isVerticalLayout,
    required this.onNavigateToHabits,
    required this.onNavigateToSleep,
    required this.onNavigateToWorkouts,
    required this.onNavigateToCalendar,
    required this.onNavigateToNutrition,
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
  int _waterGoal = 2500;
  NutritionLog? _dayNutrition;
  int _targetKcal = 2400;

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

  @override
  void dispose() {
    _quickTaskCtrl.dispose();
    super.dispose();
  }

  String _keyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() => _loading = true);
    final selKey = _keyOf(_selectedDay);
    final profile = await UserProfileSettings.load();
    final habits = await _db.getHabits();
    final habitLogs = await _db.getHabitLogsForMonth(_selectedDay.year, _selectedDay.month);
    final sleepYear = await _db.getSleepForYear(_selectedDay.year);
    final workoutsYear = await _db.getWorkouts(year: _selectedDay.year);
    final water = await _db.getWaterForDate(selKey);
    final tasks = await _db.getTasksForDate(selKey);
    final nutr = await _db.getNutritionForDate(selKey);
    final metrics = await _db.getBodyMetrics();

    double? weight;
    double? height;
    for (final m in metrics) {
      if (weight == null && m.metricName == 'Вес') weight = m.value;
      if (height == null && m.metricName == 'Рост') height = m.value;
    }
    int kcalGoal = 2400;
    if (weight != null && height != null && height > 0) {
      kcalGoal = HealthCalculator.calculate(weightKg: weight, heightCm: height, profile: profile).targetCalories;
    }

    if (!mounted) return;
    setState(() {
      _habits = habits;
      _habitLogs = habitLogs;
      _sleepYear = sleepYear;
      _workoutsYear = workoutsYear;
      _waterMl = water;
      _waterGoal = profile.waterGoalMl;
      _dayTasks = tasks;
      _dayNutrition = nutr;
      _targetKcal = kcalGoal;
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
    final screenW = MediaQuery.of(context).size.width;
    final narrow = widget.isVerticalLayout || screenW < 920;

    final dayHabitDone = _habitLogs[selKey]?.length ?? 0;
    final dayHabitPct = _habits.isEmpty ? 0.0 : (dayHabitDone / _habits.length);
    final tasksDone = _dayTasks.where((t) => t.isDone).length;
    final taskPct = _dayTasks.isEmpty ? 0.0 : (tasksDone / _dayTasks.length);
    final sleepLvl = _sleepYear[selKey];
    final sleepPct = sleepLvl != null ? (sleepLvl.estimatedHours / 8.0).clamp(0.0, 1.0) : 0.0;
    final waterPct = (_waterMl / _waterGoal).clamp(0.0, 1.0);
    final kcalToday = _dayNutrition?.calories ?? 0;
    final kcalPct = _targetKcal > 0 ? (kcalToday / _targetKcal).clamp(0.0, 1.0) : 0.0;
    final dayWorkouts = _workoutsYear.where((w) => w.date == selKey).toList();
    final overallPct = ((dayHabitPct + taskPct + waterPct + (sleepLvl != null ? 1.0 : 0.0)) / 4 * 100).round();

    final avgSleep = _sleepYear.isEmpty
        ? '—'
        : '${(_sleepYear.values.fold<double>(0, (s, e) => s + e.estimatedHours) / _sleepYear.length).toStringAsFixed(1)} ч';
    final totalTonnage = _workoutsYear.fold<double>(0, (s, w) => s + w.tonnage);
    final totalPushups = _workoutsYear.where((w) => w.exercise.toLowerCase().contains('отжим')).fold<int>(0, (s, w) => s + w.totalReps);

    double chest = 0, core = 0, arms = 0, legs = 0;
    for (final w in _workoutsYear) {
      final ex = w.exercise.toLowerCase();
      if (ex.contains('отжим') || ex.contains('жим') || ex.contains('брусь')) chest += 0.25;
      if (ex.contains('пресс') || ex.contains('план')) core += 0.25;
      if (ex.contains('подтяг') || ex.contains('тяг') || ex.contains('бицепс')) arms += 0.25;
      if (ex.contains('присед') || ex.contains('бег') || ex.contains('станов')) legs += 0.25;
    }

    final monday = _selectedDay.subtract(Duration(days: (_selectedDay.weekday - 1) % 7));
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));

    // Compact flex KPI row (never stretched into huge empty squares!)
    final kpis = narrow
        ? Column(
            children: [
              Row(children: [
                Expanded(child: TalmoKpiCard(inverted: true, icon: Icons.bolt_rounded, label: 'Прогресс дня', value: '$overallPct%', numericTarget: overallPct.toDouble(), numericSuffix: '%', delta: '$dayHabitDone/${_habits.length} привычек', deltaPositive: overallPct >= 50)),
                const SizedBox(width: 12),
                Expanded(child: TalmoKpiCard(icon: Icons.bedtime_outlined, label: 'Средний сон', value: avgSleep, delta: '${_sleepYear.length} дн. в ${_selectedDay.year}', deltaPositive: _sleepYear.isNotEmpty, onTap: widget.onNavigateToSleep)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TalmoKpiCard(icon: Icons.water_drop_outlined, label: 'Вода сегодня', value: '$_waterMl мл', delta: 'цель $_waterGoal мл', deltaPositive: _waterMl >= _waterGoal)),
                const SizedBox(width: 12),
                Expanded(child: TalmoKpiCard(icon: Icons.local_fire_department_outlined, label: 'Калории', value: '$kcalToday', delta: 'цель $_targetKcal ккал', deltaPositive: kcalToday > 0, onTap: widget.onNavigateToNutrition)),
              ]),
            ],
          )
        : Row(
            children: [
              Expanded(child: TalmoKpiCard(inverted: true, icon: Icons.bolt_rounded, label: 'Прогресс дня', value: '$overallPct%', numericTarget: overallPct.toDouble(), numericSuffix: '%', delta: '$dayHabitDone/${_habits.length} привычек', deltaPositive: overallPct >= 50)),
              const SizedBox(width: 14),
              Expanded(child: TalmoKpiCard(icon: Icons.bedtime_outlined, label: 'Средний сон (${_selectedDay.year})', value: avgSleep, delta: '${_sleepYear.length} дн. отмечено', deltaPositive: _sleepYear.isNotEmpty, onTap: widget.onNavigateToSleep)),
              const SizedBox(width: 14),
              Expanded(child: TalmoKpiCard(icon: Icons.water_drop_outlined, label: 'Вода сегодня', value: '$_waterMl мл', delta: '${(waterPct * 100).round()}% из $_waterGoal мл', deltaPositive: _waterMl >= _waterGoal)),
              const SizedBox(width: 14),
              Expanded(child: TalmoKpiCard(icon: Icons.fitness_center, label: 'Спорт (${_selectedDay.year})', value: '${_workoutsYear.length} тр.', delta: totalPushups > 0 ? '$totalPushups отжим.' : '${totalTonnage.toStringAsFixed(0)} кг', deltaPositive: _workoutsYear.isNotEmpty, onTap: widget.onNavigateToWorkouts)),
            ],
          );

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
                  title: 'Сегодня',
                  subtitle: '${_weekdaysFull[(_selectedDay.weekday - 1) % 7]}, ${_selectedDay.day} ${_monthsGen[_selectedDay.month - 1]} ${_selectedDay.year} · личная сводка дня',
                  infoButton: const InfoIconButton(
                    title: 'Экран «Сегодня»',
                    summary: 'Центр управления вашим днём: быстрая отметка привычек, задач, воды, сна и обзор активности.',
                    howToUse: [
                      'Выберите любой день недели в верхней ленте, чтобы посмотреть или отметить его данные.',
                      'Добавляйте воду кнопками +250 / +500 мл — цель меняется в Настройках.',
                      'Нажмите на карточку KPI (Сон, Спорт, Калории), чтобы сразу перейти в нужный раздел.',
                    ],
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(99), border: Border.all(color: c.border), boxShadow: c.shadow),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(color: c.good, shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        Text('Локально · SQLite', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.ink)),
                      ],
                    ),
                  ),
                ),

                StaggerReveal(child: kpis),
                const SizedBox(height: 16),

                narrow
                    ? Column(children: [
                        StaggerReveal(delayMs: 60, child: _todayPlanCard(c, weekDays, selKey)),
                        const SizedBox(height: 16),
                        StaggerReveal(delayMs: 120, child: _darkSpotlightCard(c, sleepLvl, waterPct, kcalToday, kcalPct)),
                      ])
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 8, child: StaggerReveal(delayMs: 60, child: _todayPlanCard(c, weekDays, selKey))),
                        const SizedBox(width: 16),
                        Expanded(flex: 4, child: StaggerReveal(delayMs: 120, child: _darkSpotlightCard(c, sleepLvl, waterPct, kcalToday, kcalPct))),
                      ]),
                const SizedBox(height: 16),

                narrow
                    ? Column(children: [
                        StaggerReveal(delayMs: 160, child: _progressSpheresCard(c, dayHabitPct, taskPct, waterPct, sleepPct, kcalPct)),
                        const SizedBox(height: 16),
                        StaggerReveal(delayMs: 200, child: _sportActivityCard(c, dayWorkouts, chest, core, arms, legs)),
                      ])
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 7, child: StaggerReveal(delayMs: 160, child: _progressSpheresCard(c, dayHabitPct, taskPct, waterPct, sleepPct, kcalPct))),
                        const SizedBox(width: 16),
                        Expanded(flex: 5, child: StaggerReveal(delayMs: 200, child: _sportActivityCard(c, dayWorkouts, chest, core, arms, legs))),
                      ]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _todayPlanCard(PlannerColors c, List<DateTime> weekDays, String selKey) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: weekDays.map((dt) {
              final k = _keyOf(dt);
              final selected = k == selKey;
              final done = _habitLogs[k]?.length ?? 0;
              final pct = _habits.isEmpty ? 0.0 : (done / _habits.length).clamp(0.0, 1.0);
              return Expanded(
                child: GestureDetector(
                  onTap: () => _selectDay(dt),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                    decoration: BoxDecoration(
                      color: selected ? c.pillBg : c.raised,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: selected ? c.pillBg : c.border),
                    ),
                    child: Column(
                      children: [
                        Text(_weekdaysShort[(dt.weekday - 1) % 7], style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: selected ? c.pillFg.withOpacity(0.75) : c.muted)),
                        const SizedBox(height: 2),
                        Text('${dt.day}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: selected ? c.pillFg : c.ink)),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 3.5,
                            backgroundColor: selected ? c.pillFg.withOpacity(0.22) : c.well,
                            color: selected ? c.pillFg : c.good,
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
            children: [
              Text('Привычки и дела', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
              const Spacer(),
              TextButton(onPressed: widget.onNavigateToHabits, child: const Text('Сетка 365 →')),
              TextButton(onPressed: widget.onNavigateToCalendar, child: const Text('Календарь →')),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickTaskCtrl,
                  onSubmitted: (_) => _addQuickTask(),
                  decoration: const InputDecoration(hintText: 'Быстро добавить задачу на выбранный день...', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _addQuickTask, child: const Text('Добавить')),
            ],
          ),
          const SizedBox(height: 12),
          if (_habits.isEmpty && _dayTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text('Добавьте привычки или первую задачу на день.', style: TextStyle(color: c.muted, fontSize: 13)),
            ),
          ..._habits.map((h) {
            final done = _habitLogs[selKey]?.contains(h.id) ?? false;
            return InkWell(
              onTap: () => _toggleHabit(h.id!),
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: done ? c.goodSoft : c.row,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: done ? c.good.withOpacity(0.45) : Colors.transparent),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? c.good : Colors.transparent,
                        border: Border.all(color: done ? c.good : c.muted, width: 1.6),
                      ),
                      child: done ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        h.name,
                        style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.w500, decoration: done ? TextDecoration.lineThrough : null, color: done ? c.muted : c.ink),
                      ),
                    ),
                    Text(h.category, style: TextStyle(fontSize: 11.5, color: c.muted)),
                  ],
                ),
              ),
            );
          }),
          ..._dayTasks.map((t) => InkWell(
                onTap: () async {
                  await _db.toggleCalendarTask(t.id!, !t.isDone);
                  final tasks = await _db.getTasksForDate(selKey);
                  setState(() => _dayTasks = tasks);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
                  child: Row(
                    children: [
                      Container(
                        width: 19,
                        height: 19,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t.isDone ? c.ink : Colors.transparent,
                          border: Border.all(color: Color(t.colorValue), width: 1.8),
                        ),
                        child: t.isDone ? Icon(Icons.check, size: 12, color: c.pillFg) : null,
                      ),
                      const SizedBox(width: 10),
                      if (t.startTime.isNotEmpty) ...[
                        Text(t.startTime, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(t.colorValue))),
                        const SizedBox(width: 7),
                      ],
                      Expanded(
                        child: Text(t.title, style: TextStyle(fontSize: 13.2, decoration: t.isDone ? TextDecoration.lineThrough : null, color: t.isDone ? c.muted : c.ink)),
                      ),
                      Text(t.isTimed ? 'Событие' : 'Задача', style: TextStyle(fontSize: 11, color: c.muted)),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }

  Widget _darkSpotlightCard(PlannerColors c, SleepLevel? sleepLvl, double waterPct, int kcalToday, double kcalPct) {
    return Container(
      decoration: c.card(inverted: true, radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('БАЛАНС ДНЯ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: c.inkCardMuted)),
              const Spacer(),
              const InfoIconButton(
                inverted: true,
                size: 20,
                title: 'Баланс дня (вода, сон, ккал)',
                summary: 'Быстрая панель контроля главных показателей восстановления.',
                howToUse: [
                  'Нажимайте +250 или +500 мл каждый раз, когда выпиваете воду.',
                  'Выберите цвет сна, чтобы сразу отметить ночь в годовой таблице 365 дней.',
                  'Нажмите «Дневник питания», чтобы автоматически посчитать КБЖУ по продуктам.',
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              LiquidWaterGlass(progress: waterPct, width: 68, height: 100, waterColor: const Color(0xFF5FA2E3), glassBorderColor: c.inkCardMuted),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$_waterMl мл', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700, color: c.inkCardText)),
                    Text('из $_waterGoal мл (${(waterPct * 100).round()}%)', style: TextStyle(fontSize: 12, color: c.inkCardMuted)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: c.inkCardFill, foregroundColor: c.inkCard, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), minimumSize: Size.zero),
                          onPressed: () => _setWater(_waterMl + 250),
                          child: const Text('+250', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: c.inkCardTrack, foregroundColor: c.inkCardText, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)), padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7), minimumSize: Size.zero),
                          onPressed: () => _setWater(_waterMl + 500),
                          child: const Text('+500', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: c.inkCardMuted, side: BorderSide(color: c.inkCardTrack), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), minimumSize: Size.zero),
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
          const SizedBox(height: 6),
          Text(sleepLvl?.subtitle ?? 'Ещё не отмечен', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.inkCardText)),
          const SizedBox(height: 9),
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
                    color: active ? lvl.color.withOpacity(0.28) : c.inkCardTrack.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: active ? lvl.color : Colors.transparent),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 7, height: 7, decoration: BoxDecoration(color: lvl.color, shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      Text(lvl.title, style: TextStyle(fontSize: 11, color: c.inkCardText, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          Divider(height: 28, color: c.inkCardTrack),
          AnimatedProgressBar(
            label: 'Питание за день',
            progress: kcalPct,
            valueText: '$kcalToday / $_targetKcal ккал',
            color: const Color(0xFF6AD092),
            inverted: true,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: c.inkCardText, backgroundColor: Colors.transparent, side: BorderSide(color: c.inkCardTrack)),
              onPressed: widget.onNavigateToNutrition,
              icon: const Icon(Icons.restaurant_outlined, size: 15),
              label: const Text('Дневник питания и КБЖУ'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressSpheresCard(PlannerColors c, double habitPct, double taskPct, double waterPct, double sleepPct, double kcalPct) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Прогресс по сферам', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
              const Spacer(),
              Text('Наглядные индикаторы дня', style: TextStyle(fontSize: 11.5, color: c.muted)),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedProgressBar(label: 'Привычки', progress: habitPct, color: c.good),
          const SizedBox(height: 13),
          AnimatedProgressBar(label: 'Задачи и события', progress: taskPct, color: c.ink),
          const SizedBox(height: 13),
          AnimatedProgressBar(label: 'Водный баланс', progress: waterPct, color: const Color(0xFF4A8FE7)),
          const SizedBox(height: 13),
          AnimatedProgressBar(label: 'Качество сна', progress: sleepPct, color: const Color(0xFF65A30D)),
          const SizedBox(height: 13),
          AnimatedProgressBar(label: 'Питание (КБЖУ к цели)', progress: kcalPct, color: const Color(0xFFD99B26)),
        ],
      ),
    );
  }

  Widget _sportActivityCard(PlannerColors c, List<WorkoutEntry> dayWorkouts, double chest, double core, double arms, double legs) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Активность мышц', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
              const Spacer(),
              OutlinedButton(onPressed: widget.onNavigateToWorkouts, child: const Text('Спорт →')),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: BodyMuscleHeatmap(chestScore: chest, coreScore: core, armsScore: arms, legsScore: legs, height: 152, showLegend: true),
          ),
          const SizedBox(height: 10),
          Text(
            dayWorkouts.isEmpty
                ? 'За сегодня тренировок нет · всего в ${_selectedDay.year}: ${_workoutsYear.length}'
                : 'Сегодня: ${dayWorkouts.map((w) => '${w.exercise} ${w.sets}×${w.reps}').join(', ')}',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
        ],
      ),
    );
  }
}
