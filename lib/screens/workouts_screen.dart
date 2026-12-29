import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/info_button.dart';
import '../widgets/liquid_widgets.dart';
import '../widgets/talmo_ui.dart';

/// Shagulin-inspired Workout Tracker with persisted custom exercises library,
/// structured workout programs/plans, and progressive overload history comparison.
class WorkoutsScreen extends StatefulWidget {
  final int year;
  const WorkoutsScreen({super.key, required this.year});

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  final _db = DbHelper.instance;
  final _setsCtrl = TextEditingController(text: '4');
  final _repsCtrl = TextEditingController(text: '12');
  final _weightCtrl = TextEditingController(text: '0');

  String _mode = 'log'; // 'log' | 'session' | 'programs' | 'exercises'
  DateTime _selectedDate = DateTime.now();
  String _selectedExercise = '';
  String _chartFilter = 'ALL';

  // Active Shagulin-style workout session timer & rest timer
  Timer? _sessionTimer;
  Timer? _restTimer;
  int _sessionSeconds = 0;
  int _restSecondsLeft = 0;
  bool _sessionRunning = false;
  List<({String name, int sets, String repsRange, String rest, double weight, int reps, bool done})> _activePlanRows = [];

  List<WorkoutEntry> _workouts = [];
  List<CustomExercise> _exercises = [];
  List<WorkoutProgram> _programs = [];
  bool _loading = true;

  static const _monthsShort = ['Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'];
  static const _muscleGroups = ['Грудь', 'Спина / Руки', 'Кор', 'Ноги', 'Кардио'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant WorkoutsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year) _load();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _restTimer?.cancel();
    _setsCtrl.dispose();
    _repsCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  void _toggleSessionTimer() {
    if (_sessionRunning) {
      _sessionTimer?.cancel();
      setState(() => _sessionRunning = false);
    } else {
      setState(() => _sessionRunning = true);
      _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _sessionSeconds++);
      });
    }
  }

  void _startRestTimer(int seconds) {
    _restTimer?.cancel();
    setState(() => _restSecondsLeft = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_restSecondsLeft <= 1) {
        t.cancel();
        setState(() => _restSecondsLeft = 0);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Отдых завершён — можно делать следующий подход!')));
      } else {
        setState(() => _restSecondsLeft--);
      }
    });
  }

  void _startProgramDay(ProgramDay day) {
    final rows = day.exercises.map((ex) {
      final last = _lastForExercise(ex.name);
      final parsedRep = int.tryParse(RegExp(r'\d+').firstMatch(ex.repsRange)?.group(0) ?? '10') ?? 10;
      return (
        name: ex.name,
        sets: ex.sets,
        repsRange: ex.repsRange,
        rest: ex.rest,
        weight: last?.weightKg ?? 0.0,
        reps: last?.reps ?? parsedRep,
        done: false,
      );
    }).toList();
    setState(() {
      _activePlanRows = rows;
      _sessionSeconds = 0;
      _mode = 'session';
    });
    if (!_sessionRunning) _toggleSessionTimer();
  }

  String _fmtDuration(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _keyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() => _loading = true);
    final workouts = await _db.getWorkouts(year: widget.year);
    final exercises = await _db.getCustomExercises();
    final programs = await _db.getWorkoutPrograms();
    if (!mounted) return;
    setState(() {
      _workouts = workouts;
      _exercises = exercises;
      _programs = programs;
      if (_selectedExercise.isEmpty || !exercises.any((e) => e.name == _selectedExercise)) {
        _selectedExercise = exercises.isNotEmpty ? exercises.first.name : 'Отжимания';
      }
      _loading = false;
    });
  }

  Future<void> _addWorkout() async {
    if (_selectedExercise.isEmpty) return;
    final sets = int.tryParse(_setsCtrl.text.trim()) ?? 0;
    final reps = int.tryParse(_repsCtrl.text.trim()) ?? 0;
    final weight = double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
    if (sets <= 0 || reps <= 0) return;

    await _db.addWorkout(WorkoutEntry(
      date: _keyOf(_selectedDate),
      exercise: _selectedExercise,
      sets: sets,
      reps: reps,
      weightKg: weight,
    ));
    await _load();
  }

  Future<void> _openAddExerciseDialog() async {
    final c = PlannerColors.of(context);
    final nameCtrl = TextEditingController();
    final dSetsCtrl = TextEditingController(text: '3');
    final dRepsCtrl = TextEditingController(text: '12');
    String group = 'Грудь';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: c.surface,
          title: Text('Новое упражнение в базу', style: TextStyle(color: c.ink)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Название упражнения')),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _muscleGroups.map((g) => ChoiceChip(label: Text(g, style: const TextStyle(fontSize: 11.5)), selected: group == g, onSelected: (_) => setS(() => group = g))).toList(),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: dSetsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Подходы по ум.'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: dRepsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Повторения по ум.'))),
                ]),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Сохранить')),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final exName = nameCtrl.text.trim();
      await _db.upsertCustomExercise(CustomExercise(
        name: exName,
        muscleGroup: group,
        defaultSets: int.tryParse(dSetsCtrl.text.trim()) ?? 3,
        defaultReps: int.tryParse(dRepsCtrl.text.trim()) ?? 12,
      ));
      _selectedExercise = exName;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Добавлено в список выбора: $exName')));
      }
    }
  }

  Future<void> _openCreateProgramDialog() async {
    final c = PlannerColors.of(context);
    final nameCtrl = TextEditingController();
    final goalCtrl = TextEditingController(text: 'Мышечная масса и сила');
    final daysCtrl = TextEditingController(text: '3');
    final exListCtrl = TextEditingController(text: 'Жим лёжа | 4 | 8-10\nПодтягивания | 4 | 8-12\nПриседания | 4 | 8-10');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Новая программа тренировок', style: TextStyle(color: c.ink)),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Название программы')),
                const SizedBox(height: 8),
                TextField(controller: goalCtrl, decoration: const InputDecoration(labelText: 'Цель программы')),
                const SizedBox(height: 8),
                TextField(controller: daysCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Тренировок в неделю')),
                const SizedBox(height: 10),
                Text('Упражнения (по одному в строке: Название | подходы | повторы)', style: TextStyle(fontSize: 11.5, color: c.muted)),
                const SizedBox(height: 6),
                TextField(controller: exListCtrl, maxLines: 5, decoration: const InputDecoration(hintText: 'Упражнение | 4 | 10-12')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Создать')),
        ],
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final parsedExercises = <ProgramExercise>[];
      for (final line in exListCtrl.text.split('\n')) {
        final parts = line.split('|').map((s) => s.trim()).toList();
        if (parts.isEmpty || parts.first.isEmpty) continue;
        parsedExercises.add(ProgramExercise(
          name: parts[0],
          sets: parts.length > 1 ? (int.tryParse(parts[1]) ?? 3) : 3,
          repsRange: parts.length > 2 && parts[2].isNotEmpty ? parts[2] : '10–12',
        ));
      }
      final day = ProgramDay(title: 'Тренировочный день', exercises: parsedExercises);
      await _db.addWorkoutProgram(WorkoutProgram(
        name: nameCtrl.text.trim(),
        goal: goalCtrl.text.trim(),
        daysPerWeek: (int.tryParse(daysCtrl.text.trim()) ?? 3).clamp(1, 7),
        planJson: jsonEncode([day.toJson()]),
      ));
      await _load();
    }
  }

  WorkoutEntry? _lastForExercise(String name) {
    for (final w in _workouts) {
      if (w.exercise == name) return w;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final narrow = MediaQuery.of(context).size.width < 920;

    final totalWorkouts = _workouts.length;
    final totalSets = _workouts.fold<int>(0, (s, w) => s + w.sets);
    final totalTonnage = _workouts.fold<double>(0, (s, w) => s + w.tonnage);
    final lastSel = _lastForExercise(_selectedExercise);

    double chest = 0, core = 0, arms = 0, legs = 0;
    for (final w in _workouts) {
      final ex = w.exercise.toLowerCase();
      if (ex.contains('отжим') || ex.contains('жим') || ex.contains('брусь')) chest += 0.22;
      if (ex.contains('пресс') || ex.contains('план')) core += 0.22;
      if (ex.contains('подтяг') || ex.contains('тяг') || ex.contains('бицепс')) arms += 0.22;
      if (ex.contains('присед') || ex.contains('бег') || ex.contains('станов')) legs += 0.22;
    }

    final monthlyBars = List.generate(12, (idx) {
      final mPrefix = '${widget.year}-${(idx + 1).toString().padLeft(2, '0')}-';
      final sum = _workouts
          .where((w) => w.date.startsWith(mPrefix) && (_chartFilter == 'ALL' || w.exercise == _chartFilter))
          .fold<int>(0, (acc, w) => acc + w.totalReps);
      return ChartBarItem(_monthsShort[idx], sum.toDouble(), color: c.good);
    });

    final allExNames = {..._exercises.map((e) => e.name), ..._workouts.map((w) => w.exercise)}.toList()..sort();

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
                  title: 'Спорт',
                  subtitle: 'Дневник прогрессии, свои упражнения и программы тренировок',
                  infoButton: const InfoIconButton(
                    title: 'Тренировки и программы',
                    summary: 'Ведите учёт подходов, повторений и рабочих весов, сохраняйте свои упражнения и тренируйтесь по готовым или собственным программам (в стиле Shagulin).',
                    howToUse: [
                      '«Журнал» — быстрая запись тренировки. При выборе упражнения показывается прошлый результат для контроля прогрессии.',
                      '«Программы» — готовые сплиты (Full Body, Upper-Lower) и создание своих программ. Можно отправить упражнение в журнал одним кликом.',
                      '«База упражнений» — добавляйте свои упражнения, и они навсегда появятся в выпадающем списке.',
                    ],
                  ),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'log', label: Text('Журнал')),
                      ButtonSegment(value: 'session', label: Text('Тренировка')),
                      ButtonSegment(value: 'programs', label: Text('Программы')),
                      ButtonSegment(value: 'exercises', label: Text('База')),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => setState(() => _mode = s.first),
                  ),
                ),

                Row(
                  children: [
                    Expanded(child: TalmoKpiCard(inverted: true, icon: Icons.fitness_center, label: 'Записей (${widget.year})', value: '$totalWorkouts', delta: '$totalSets подходов', deltaPositive: totalWorkouts > 0)),
                    const SizedBox(width: 12),
                    Expanded(child: TalmoKpiCard(icon: Icons.scale_outlined, label: 'Общий тоннаж', value: '${totalTonnage.toStringAsFixed(0)} кг', delta: 'вес × повторы', deltaPositive: totalTonnage > 0)),
                    const SizedBox(width: 12),
                    Expanded(child: TalmoKpiCard(icon: Icons.list_alt_outlined, label: 'Упражнений в базе', value: '${_exercises.length}', delta: '${_programs.length} программ', deltaPositive: true)),
                  ],
                ),
                const SizedBox(height: 16),

                if (_mode == 'log') ...[
                  narrow
                      ? Column(children: [
                          _buildLogEntryCard(c, allExNames, lastSel),
                          const SizedBox(height: 16),
                          _buildHeatmapCard(c, chest, core, arms, legs),
                        ])
                      : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(flex: 65, child: _buildLogEntryCard(c, allExNames, lastSel)),
                          const SizedBox(width: 16),
                          Expanded(flex: 35, child: _buildHeatmapCard(c, chest, core, arms, legs)),
                        ]),
                  const SizedBox(height: 16),
                  Container(
                    decoration: c.card(radius: 24),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Годовой прогресс (${widget.year})', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: allExNames.contains(_chartFilter) || _chartFilter == 'ALL' ? _chartFilter : 'ALL',
                                  dropdownColor: c.raised,
                                  style: TextStyle(color: c.ink, fontSize: 12.5),
                                  items: [
                                    const DropdownMenuItem(value: 'ALL', child: Text('Все упражнения')),
                                    ...allExNames.map((e) => DropdownMenuItem(value: e, child: Text(e))),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _chartFilter = v);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SimpleBarChart(items: monthlyBars),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildRecentLogCard(c),
                ] else if (_mode == 'session')
                  _buildActiveSessionView(c)
                else if (_mode == 'programs')
                  _buildProgramsView(c)
                else
                  _buildExercisesDbView(c),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogEntryCard(PlannerColors c, List<String> allExNames, WorkoutEntry? lastSel) {
    final safeVal = allExNames.contains(_selectedExercise) ? _selectedExercise : (allExNames.isNotEmpty ? allExNames.first : null);
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Записать тренировку', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              OutlinedButton.icon(onPressed: _openAddExerciseDialog, icon: const Icon(Icons.add, size: 15), label: const Text('Своё упражнение')),
            ],
          ),
          if (lastSel != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: c.goodSoft, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Icon(Icons.trending_up, size: 16, color: c.good),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Прошлая сессия «${lastSel.exercise}» (${lastSel.date}): ${lastSel.sets}×${lastSel.reps}${lastSel.weightKg > 0 ? ' @ ${lastSel.weightKg} кг' : ''}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.good),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today, size: 15),
                label: Text(_keyOf(_selectedDate)),
                onPressed: () async {
                  final picked = await showDatePicker(context: context, initialDate: _selectedDate, firstDate: DateTime(2020), lastDate: DateTime(2035));
                  if (picked != null) setState(() => _selectedDate = picked);
                },
              ),
              if (safeVal != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: safeVal,
                      dropdownColor: c.raised,
                      style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w600),
                      items: allExNames.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _selectedExercise = v;
                            final found = _exercises.where((ex) => ex.name == v).toList();
                            if (found.isNotEmpty) {
                              _setsCtrl.text = found.first.defaultSets.toString();
                              _repsCtrl.text = found.first.defaultReps.toString();
                            }
                          });
                        }
                      },
                    ),
                  ),
                ),
              SizedBox(width: 96, child: TextField(controller: _setsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Подходы', isDense: true))),
              SizedBox(width: 102, child: TextField(controller: _repsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Повторы', isDense: true))),
              SizedBox(width: 102, child: TextField(controller: _weightCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Вес (кг)', isDense: true))),
              FilledButton.icon(onPressed: _addWorkout, icon: const Icon(Icons.add, size: 17), label: const Text('Записать')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeatmapCard(PlannerColors c, double chest, double core, double arms, double legs) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Карта нагрузки мышц', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 12),
          Center(child: BodyMuscleHeatmap(chestScore: chest, coreScore: core, armsScore: arms, legsScore: legs, height: 150, showLegend: true)),
        ],
      ),
    );
  }

  Widget _buildRecentLogCard(PlannerColors c) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Последние тренировки', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 10),
          if (_workouts.isEmpty)
            Text('Записей за ${widget.year} год пока нет.', style: TextStyle(color: c.muted))
          else
            ..._workouts.take(25).map((w) => Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${w.exercise} · ${w.sets}×${w.reps}${w.weightKg > 0 ? ' (${w.weightKg} кг)' : ''}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.ink)),
                            Text('${w.date} · итого ${w.totalReps} повт.${w.tonnage > 0 ? ' · тоннаж ${w.tonnage.toStringAsFixed(0)} кг' : ''}', style: TextStyle(fontSize: 11.5, color: c.muted)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 17, color: c.muted),
                        onPressed: () async {
                          await _db.deleteWorkout(w.id!);
                          await _load();
                        },
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildActiveSessionView(PlannerColors c) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Активная тренировка (в стиле Shagulin)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink)),
                  Text('Секундомер: ${_fmtDuration(_sessionSeconds)}${_restSecondsLeft > 0 ? ' · Отдых: ${_fmtDuration(_restSecondsLeft)}' : ''}', style: TextStyle(fontSize: 13, color: _restSecondsLeft > 0 ? c.warn : c.good, fontWeight: FontWeight.w700)),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _toggleSessionTimer,
                    icon: Icon(_sessionRunning ? Icons.pause : Icons.play_arrow, size: 17),
                    label: Text(_sessionRunning ? 'Пауза' : 'Старт'),
                  ),
                  for (final sec in [60, 90, 120, 180])
                    OutlinedButton(onPressed: () => _startRestTimer(sec), child: Text('Отдых $secс')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_activePlanRows.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  Text('Выберите день в разделе «Программы» и нажмите «Начать тренировку», чтобы запустить чеклист с таймером отдыха.', textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => setState(() => _mode = 'programs'), child: const Text('Открыть программы →')),
                ],
              ),
            )
          else ...[
            ...List.generate(_activePlanRows.length, (i) {
              final r = _activePlanRows[i];
              final last = _lastForExercise(r.name);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: r.done ? c.goodSoft : c.surfaceAlt,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: r.done ? c.good : c.border),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: r.done,
                          activeColor: c.good,
                          onChanged: (v) async {
                            final checked = v ?? false;
                            setState(() {
                              _activePlanRows[i] = (name: r.name, sets: r.sets, repsRange: r.repsRange, rest: r.rest, weight: r.weight, reps: r.reps, done: checked);
                            });
                            if (checked) {
                              await _db.addWorkout(WorkoutEntry(date: _keyOf(DateTime.now()), exercise: r.name, sets: r.sets, reps: r.reps, weightKg: r.weight));
                              _startRestTimer(90);
                              await _load();
                            }
                          },
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${r.name} · ${r.sets}×${r.repsRange}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink, decoration: r.done ? TextDecoration.lineThrough : null)),
                            Text(
                              last != null ? 'Прошлый раз: ${last.sets}×${last.reps}${last.weightKg > 0 ? ' @ ${last.weightKg} кг' : ''}' : 'Первая запись упражнения',
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 82,
                          child: TextFormField(
                            initialValue: r.weight.toString(),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Вес', isDense: true),
                            onChanged: (val) {
                              final w = double.tryParse(val.replaceAll(',', '.')) ?? 0.0;
                              _activePlanRows[i] = (name: r.name, sets: r.sets, repsRange: r.repsRange, rest: r.rest, weight: w, reps: r.reps, done: r.done);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 72,
                          child: TextFormField(
                            initialValue: r.reps.toString(),
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Повт.', isDense: true),
                            onChanged: (val) {
                              final rep = int.tryParse(val) ?? r.reps;
                              _activePlanRows[i] = (name: r.name, sets: r.sets, repsRange: r.repsRange, rest: r.rest, weight: r.weight, reps: rep, done: r.done);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildProgramsView(PlannerColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(onPressed: _openCreateProgramDialog, icon: const Icon(Icons.add, size: 17), label: const Text('Создать программу')),
        ),
        const SizedBox(height: 12),
        ..._programs.map((prog) {
          List<ProgramDay> days = [];
          try {
            final raw = jsonDecode(prog.planJson) as List;
            days = raw.whereType<Map<String, dynamic>>().map(ProgramDay.fromJson).toList();
          } catch (_) {}

          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: c.card(radius: 22),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(prog.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink)),
                          Text('${prog.goal} · ${prog.daysPerWeek}×/неделю', style: TextStyle(fontSize: 12.5, color: c.muted)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.delete_outline, color: c.muted, size: 19),
                      onPressed: () async {
                        await _db.deleteWorkoutProgram(prog.id!);
                        await _load();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...days.map((d) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(16)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(d.title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.ink))),
                              FilledButton.icon(
                                onPressed: () => _startProgramDay(d),
                                icon: const Icon(Icons.play_arrow, size: 15),
                                label: const Text('Начать тренировку'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...d.exercises.map((ex) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    Expanded(child: Text('${ex.name} · ${ex.sets}×${ex.repsRange} (отдых ${ex.rest})', style: TextStyle(fontSize: 12.8, color: c.ink2))),
                                    TextButton(
                                      onPressed: () {
                                        final parsedRep = int.tryParse(RegExp(r'\d+').firstMatch(ex.repsRange)?.group(0) ?? '10') ?? 10;
                                        setState(() {
                                          _selectedExercise = ex.name;
                                          _setsCtrl.text = ex.sets.toString();
                                          _repsCtrl.text = parsedRep.toString();
                                          _mode = 'log';
                                        });
                                      },
                                      child: const Text('В журнал →'),
                                    ),
                                  ],
                                ),
                              )),
                        ],
                      ),
                    )),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildExercisesDbView(PlannerColors c) {
    return Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Моя база упражнений (${_exercises.length})', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              FilledButton.icon(onPressed: _openAddExerciseDialog, icon: const Icon(Icons.add, size: 17), label: const Text('Добавить')),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _exercises.map((ex) => Container(
                  width: 240,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ex.name, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.ink)),
                            Text('${ex.muscleGroup} · ${ex.defaultSets}×${ex.defaultReps}', style: TextStyle(fontSize: 11.5, color: c.muted)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 16, color: c.muted),
                        onPressed: () async {
                          await _db.deleteCustomExercise(ex.id!);
                          await _load();
                        },
                      ),
                    ],
                  ),
                )).toList(),
          ),
        ],
      ),
    );
  }
}
