import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../services/ai_coach_service.dart';
import '../services/health_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_ui.dart';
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
  UserProfileSettings _profile = const UserProfileSettings();
  List<Habit> _habits = [];
  Map<String, Set<int>> _habitLogs = {};
  Map<String, SleepLevel> _sleepYear = {};
  List<WorkoutEntry> _workoutsYear = [];
  List<CalendarTask> _dayTasks = [];
  int _waterMl = 0;
  int _stepsToday = 0;
  double _sleepDialHours = 7.5;
  NutritionLog? _dayNutrition;
  int _targetKcal = 2400;
  int _celebrationTrigger = 0;
  List<AiInsight> _aiInsights = [];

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

  SleepLevel _hoursToLevel(double h) {
    if (h < 6.0) return SleepLevel.red;
    if (h < 7.0) return SleepLevel.yellow;
    if (h < 8.0) return SleepLevel.lime;
    return SleepLevel.green;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final selKey = _keyOf(_selectedDay);
    final profile = await UserProfileSettings.load();
    final habits = await _db.getHabits();
    final habitLogs = await _db.getHabitLogsForMonth(_selectedDay.year, _selectedDay.month);
    final sleepYear = await _db.getSleepForYear(_selectedDay.year);
    final workoutsYear = await _db.getWorkouts(year: _selectedDay.year);
    final water = await _db.getWaterForDate(selKey);
    final steps = await _db.getStepsForDate(selKey);
    final tasks = await _db.getTasksForDate(selKey);
    final nutr = await _db.getNutritionForDate(selKey);
    final metrics = await _db.getBodyMetrics();
    final insights = await AiCoachService.instance.generateLocalInsights();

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
      _profile = profile;
      _habits = habits;
      _habitLogs = habitLogs;
      _sleepYear = sleepYear;
      _sleepDialHours = sleepYear[selKey]?.estimatedHours ?? 7.5;
      _workoutsYear = workoutsYear;
      _waterMl = water;
      _stepsToday = steps;
      _dayTasks = tasks;
      _dayNutrition = nutr;
      _targetKcal = kcalGoal;
      _aiInsights = insights;
      _loading = false;
    });
  }

  Future<void> _openAiCoachDialog() async {
    final c = PlannerColors.of(context);
    final qCtrl = TextEditingController();
    String? answer;
    bool asking = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: c.surface,
          title: Row(
            children: [
              Icon(Icons.auto_awesome, color: c.good, size: 20),
              const SizedBox(width: 8),
              Text('ИИ-помощник PulseTrack', style: TextStyle(color: c.ink, fontSize: 17, fontWeight: FontWeight.w700)),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Анализ ваших локальных данных:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted)),
                  const SizedBox(height: 8),
                  ..._aiInsights.map((ins) => Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ins.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.ink)),
                            const SizedBox(height: 3),
                            Text(ins.body, style: TextStyle(fontSize: 12, color: c.muted, height: 1.38)),
                          ],
                        ),
                      )),
                  const Divider(height: 20),
                  Text('Задать вопрос облачному ИИ (опционально, по вашему API-ключу в Настройках):', style: TextStyle(fontSize: 11.5, color: c.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: qCtrl, decoration: const InputDecoration(hintText: 'Напр. Что улучшить в тренировках?', isDense: true))),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: asking
                            ? null
                            : () async {
                                if (qCtrl.text.trim().isEmpty) return;
                                setS(() => asking = true);
                                final res = await AiCoachService.instance.askCloudCoach(qCtrl.text.trim());
                                if (ctx.mounted) setS(() {
                                  answer = res;
                                  asking = false;
                                });
                              },
                        child: Text(asking ? '...' : 'Спросить'),
                      ),
                    ],
                  ),
                  if (answer != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: c.goodSoft, borderRadius: BorderRadius.circular(12)),
                      child: Text(answer!, style: TextStyle(fontSize: 12.5, color: c.ink, height: 1.4)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть'))],
        ),
      ),
    );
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
        if (_habits.isNotEmpty && set.length == _habits.length) _celebrationTrigger++;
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

  Future<void> _setSteps(int next) async {
    final safe = next.clamp(0, 100000);
    await _db.setStepsForDate(_keyOf(_selectedDay), safe);
    setState(() => _stepsToday = safe);
  }

  Future<void> _saveSleepDial(double hours) async {
    final lvl = _hoursToLevel(hours);
    final key = _keyOf(_selectedDay);
    await _db.setSleepDay(key, lvl);
    setState(() {
      _sleepDialHours = hours;
      _sleepYear[key] = lvl;
    });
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
    final waterPct = (_waterMl / _profile.waterGoalMl).clamp(0.0, 1.0);
    final stepsPct = (_stepsToday / _profile.stepsGoal).clamp(0.0, 1.0);
    final kcalToday = _dayNutrition?.calories ?? 0;
    final kcalPct = _targetKcal > 0 ? (kcalToday / _targetKcal).clamp(0.0, 1.0) : 0.0;
    final dayWorkouts = _workoutsYear.where((w) => w.date == selKey).toList();
    final overallPct = ((dayHabitPct + taskPct + waterPct + stepsPct + (sleepLvl != null ? 1.0 : 0.0)) / 5 * 100).round();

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

    final greeting = _profile.displayName.isNotEmpty ? 'Привет, ${_profile.displayName}' : 'Сегодня';

    return ListView(
      padding: EdgeInsets.fromLTRB(narrow ? 14 : 26, 10, narrow ? 14 : 26, 36),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TalmoPageHeader(
                      title: greeting,
                      subtitle: '${_weekdaysFull[(_selectedDay.weekday - 1) % 7]}, ${_selectedDay.day} ${_monthsGen[_selectedDay.month - 1]} ${_selectedDay.year} · всё под рукой',
                      infoButton: const InfoIconButton(
                        title: 'Экран «Сегодня»',
                        summary: 'Главный дашборд в стиле Liquid Glass: приветствие, живые часы, лента недели, быстрые задачи, стакан воды, круговой циферблат сна и кольцо шагов.',
                        howToUse: [
                          'На главном экране показаны топ-6 привычек, чтобы карточка оставалась компактной — все остальные доступны по кнопке «Все привычки →».',
                          'Двигайте ползунок на циферблате сна, чтобы сразу записать ночь в годовую сетку 365.',
                          'Имя для приветствия можно задать в Настройках.',
                        ],
                      ),
                      trailing: const LiveClockBadge(),
                    ),

                    // 1:1 Reference Top Bento Row: Readiness Gauge (4) | Water & Sleep Dial (5) | Contrast Steps (3)
                    narrow
                        ? Column(children: [
                            StaggerReveal(child: _readinessCard(c, overallPct, dayHabitPct, waterPct, stepsPct)),
                            const SizedBox(height: 16),
                            StaggerReveal(delayMs: 60, child: _darkSpotlightCard(c, waterPct, kcalToday, kcalPct)),
                            const SizedBox(height: 16),
                            StaggerReveal(delayMs: 100, child: _stepsGlassCard(c)),
                          ])
                        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(flex: 4, child: StaggerReveal(child: _readinessCard(c, overallPct, dayHabitPct, waterPct, stepsPct))),
                            const SizedBox(width: 16),
                            Expanded(flex: 5, child: StaggerReveal(delayMs: 60, child: _darkSpotlightCard(c, waterPct, kcalToday, kcalPct))),
                            const SizedBox(width: 16),
                            Expanded(flex: 3, child: StaggerReveal(delayMs: 100, child: _stepsGlassCard(c))),
                          ]),
                    const SizedBox(height: 16),

                    // Second Bento Row: Focus & Habits (7) | Dual Body Muscle Heatmap (5)
                    narrow
                        ? Column(children: [
                            StaggerReveal(delayMs: 140, child: _todayPlanCard(c, weekDays, selKey)),
                            const SizedBox(height: 16),
                            StaggerReveal(delayMs: 180, child: _sportActivityCard(c, dayWorkouts, chest, core, arms, legs)),
                          ])
                        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(flex: 7, child: StaggerReveal(delayMs: 140, child: _todayPlanCard(c, weekDays, selKey))),
                            const SizedBox(width: 16),
                            Expanded(flex: 5, child: StaggerReveal(delayMs: 180, child: _sportActivityCard(c, dayWorkouts, chest, core, arms, legs))),
                          ]),
                    const SizedBox(height: 16),

                    // Third Bento Row: Progress Bars (6) | AI Coach (6)
                    narrow
                        ? Column(children: [
                            StaggerReveal(delayMs: 220, child: _progressSpheresCard(c, dayHabitPct, taskPct, waterPct, sleepPct, kcalPct, stepsPct)),
                            const SizedBox(height: 16),
                            StaggerReveal(delayMs: 260, child: _aiCoachCard(c)),
                          ])
                        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(flex: 6, child: StaggerReveal(delayMs: 220, child: _progressSpheresCard(c, dayHabitPct, taskPct, waterPct, sleepPct, kcalPct, stepsPct))),
                            const SizedBox(width: 16),
                            Expanded(flex: 6, child: StaggerReveal(delayMs: 260, child: _aiCoachCard(c))),
                          ]),
                  ],
                ),
                // Subtle celebration burst when completing all today's habits/tasks
                Positioned(top: 120, right: 80, child: CelebrationBurst(trigger: _celebrationTrigger)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _readinessCard(PlannerColors c, int overallPct, double habitPct, double waterPct, double stepsPct) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('ГОТОВНОСТЬ ДНЯ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: c.muted)),
              const Spacer(),
              Text(overallPct >= 70 ? 'Высокая' : 'В процессе', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.good)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              RadialTickGauge(score: overallPct, size: 116, label: 'из 100'),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    AnimatedProgressBar(label: 'Привычки', progress: habitPct, color: c.good, height: 7),
                    const SizedBox(height: 10),
                    AnimatedProgressBar(label: 'Вода', progress: waterPct, color: c.accentBlue, height: 7),
                    const SizedBox(height: 10),
                    AnimatedProgressBar(label: 'Шаги', progress: stepsPct, color: const Color(0xFF818CF8), height: 7),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _todayPlanCard(PlannerColors c, List<DateTime> weekDays, String selKey) {
    final visibleHabits = _habits.take(6).toList();
    final hasMore = _habits.length > 6;

    return GlassCard(
      radius: 24,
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
                      color: selected ? c.pillBg : c.raised.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: selected ? c.pillBg : c.border),
                    ),
                    child: Column(
                      children: [
                        Text(_weekdaysShort[(dt.weekday - 1) % 7], style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: selected ? c.pillFg.withValues(alpha: 0.75) : c.muted)),
                        const SizedBox(height: 2),
                        Text('${dt.day}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: selected ? c.pillFg : c.ink)),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 3.5,
                            backgroundColor: selected ? c.pillFg.withValues(alpha: 0.22) : c.well,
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
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Фокус дня', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              TextButton(onPressed: widget.onNavigateToHabits, child: Text(hasMore ? 'Все (${_habits.length}) →' : 'Сетка 365 →')),
              TextButton(onPressed: widget.onNavigateToCalendar, child: const Text('Календарь →')),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickTaskCtrl,
                  onSubmitted: (_) => _addQuickTask(),
                  decoration: const InputDecoration(hintText: 'Добавить задачу на сегодня...', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _addQuickTask, child: const Text('Добавить')),
            ],
          ),
          const SizedBox(height: 12),
          if (visibleHabits.isEmpty && _dayTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text('На сегодня пока пусто — добавьте задачу или привычку.', style: TextStyle(color: c.muted, fontSize: 13)),
            ),
          ...visibleHabits.map((h) {
            final done = _habitLogs[selKey]?.contains(h.id) ?? false;
            return InkWell(
              onTap: () => _toggleHabit(h.id!),
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: done ? c.goodSoft : c.row.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: done ? c.good.withValues(alpha: 0.45) : Colors.transparent),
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.w500, decoration: done ? TextDecoration.lineThrough : null, color: done ? c.muted : c.ink),
                      ),
                    ),
                    Text(h.category, style: TextStyle(fontSize: 11.2, color: c.muted)),
                  ],
                ),
              ),
            );
          }),
          ..._dayTasks.take(5).map((t) => InkWell(
                onTap: () async {
                  await _db.toggleCalendarTask(t.id!, !t.isDone);
                  if (!t.isDone && _dayTasks.where((x) => !x.isDone).length == 1) {
                    setState(() => _celebrationTrigger++);
                  }
                  final tasks = await _db.getTasksForDate(selKey);
                  setState(() => _dayTasks = tasks);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(color: c.raised.withValues(alpha: 0.78), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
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
                        child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.2, decoration: t.isDone ? TextDecoration.lineThrough : null, color: t.isDone ? c.muted : c.ink)),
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

  Widget _darkSpotlightCard(PlannerColors c, double waterPct, int kcalToday, double kcalPct) {
    return GlassCard(
      inverted: true,
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('БАЛАНС И ГОТОВНОСТЬ ДНЯ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: c.inkCardMuted)),
              const Spacer(),
              const InfoIconButton(
                inverted: true,
                size: 20,
                title: 'Баланс дня (вода, сон, ккал)',
                summary: 'Индекс готовности дня, живой стакан воды, интерактивный циферблат сна с ползунком и полоса питания.',
                howToUse: [
                  'Нажимайте +250 или +500 мл при каждом стакане воды.',
                  'Перетащите ползунок на циферблате сна — цвет и запись в сетке 365 обновятся автоматически.',
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              RadialTickGauge(
                score: ((waterPct + (_sleepDialHours / 8.0).clamp(0.0, 1.0) + kcalPct) / 3 * 100).round(),
                size: 98,
                label: 'готовность',
              ),
              const SizedBox(width: 12),
              LiquidWaterGlass(progress: waterPct, width: 58, height: 86, waterColor: const Color(0xFF5FA2E3), glassBorderColor: c.inkCardMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$_waterMl мл', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: c.inkCardText)),
                    Text('из ${_profile.waterGoalMl} мл (${(waterPct * 100).round()}%)', style: TextStyle(fontSize: 11.5, color: c.inkCardMuted)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: c.inkCardFill, foregroundColor: c.inkCard, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero),
                          onPressed: () => _setWater(_waterMl + 250),
                          child: const Text('+250', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: c.inkCardTrack, foregroundColor: c.inkCardText, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero),
                          onPressed: () => _setWater(_waterMl + 500),
                          child: const Text('+500', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11.5)),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: c.inkCardMuted, side: BorderSide(color: c.inkCardTrack), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)), padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), minimumSize: Size.zero),
                          onPressed: () => _setWater(_waterMl - 250),
                          child: const Text('-250', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: 24, color: c.inkCardTrack),
          InteractiveSleepDial(
            hours: _sleepDialHours,
            onChanged: (v) => setState(() => _sleepDialHours = v),
            onChangeEnd: _saveSleepDial,
          ),
          Divider(height: 20, color: c.inkCardTrack),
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

  Widget _stepsGlassCard(PlannerColors c) {
    final fg = c.isDark ? const Color(0xFF0A0F18) : const Color(0xFFF8FAFC);
    final muted = c.isDark ? const Color(0xFF475569) : const Color(0xFF94A3B8);
    final pct = (_stepsToday / _profile.stepsGoal).clamp(0.0, 1.0);
    return GlassCard(
      contrast: true,
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('ШАГИ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: muted)),
              Text('${(pct * 100).round()}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
            ],
          ),
          const SizedBox(height: 10),
          Text('${(_stepsToday / 1000).toStringAsFixed(1)}k', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: fg, letterSpacing: -1)),
          Text('из ${(_profile.stepsGoal / 1000).toStringAsFixed(1)}k шагов', style: TextStyle(fontSize: 12, color: muted)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: fg, backgroundColor: Colors.transparent, side: BorderSide(color: muted.withValues(alpha: 0.45)), padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6), minimumSize: Size.zero),
                onPressed: () => _setSteps(_stepsToday + 1000),
                child: const Text('+1 000', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: muted, backgroundColor: Colors.transparent, side: BorderSide(color: muted.withValues(alpha: 0.3)), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero),
                onPressed: () => _setSteps(_stepsToday - 1000),
                child: const Text('-1 000', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _progressSpheresCard(PlannerColors c, double habitPct, double taskPct, double waterPct, double sleepPct, double kcalPct, double stepsPct) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Прогресс по сферам', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              Text('Индикаторы дня', style: TextStyle(fontSize: 11.5, color: c.muted)),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedProgressBar(label: 'Привычки', progress: habitPct, color: c.good),
          const SizedBox(height: 11),
          AnimatedProgressBar(label: 'Задачи и события', progress: taskPct, color: c.ink),
          const SizedBox(height: 11),
          AnimatedProgressBar(label: 'Водный баланс', progress: waterPct, color: const Color(0xFF4A8FE7)),
          const SizedBox(height: 11),
          AnimatedProgressBar(label: 'Шаги', progress: stepsPct, color: const Color(0xFF6366F1)),
          const SizedBox(height: 11),
          AnimatedProgressBar(label: 'Качество сна', progress: sleepPct, color: const Color(0xFF65A30D)),
          const SizedBox(height: 11),
          AnimatedProgressBar(label: 'Питание (КБЖУ к цели)', progress: kcalPct, color: const Color(0xFFD99B26)),
        ],
      ),
    );
  }

  Widget _aiCoachCard(PlannerColors c) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 18, color: c.good),
              const SizedBox(width: 8),
              Text('ИИ-коуч и рекомендации', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: _openAiCoachDialog,
                icon: const Icon(Icons.chat_bubble_outline, size: 15),
                label: const Text('Спросить ИИ'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_aiInsights.isEmpty)
            Text('Продолжайте отмечать сон, воду и тренировки — здесь появятся персональные советы.', style: TextStyle(fontSize: 12.5, color: c.muted))
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _aiInsights.take(3).map((ins) => Container(
                    constraints: const BoxConstraints(minWidth: 240, maxWidth: 420),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: c.surfaceAlt.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ins.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.ink)),
                        const SizedBox(height: 3),
                        Text(ins.body, style: TextStyle(fontSize: 12, color: c.muted, height: 1.35)),
                      ],
                    ),
                  )).toList(),
            ),
        ],
      ),
    );
  }

  Widget _sportActivityCard(PlannerColors c, List<WorkoutEntry> dayWorkouts, double chest, double core, double arms, double legs) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Активность мышц', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              OutlinedButton(onPressed: widget.onNavigateToWorkouts, child: const Text('Спорт →')),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: BodyMuscleHeatmap(chestScore: chest, coreScore: core, armsScore: arms, legsScore: legs, height: 156, showLegend: true),
          ),
          const SizedBox(height: 10),
          Text(
            dayWorkouts.isEmpty
                ? 'Сегодня тренировок нет · всего в ${_selectedDay.year}: ${_workoutsYear.length}'
                : 'Сегодня: ${dayWorkouts.map((w) => '${w.exercise} ${w.sets}×${w.reps}').join(', ')}',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
        ],
      ),
    );
  }
}
