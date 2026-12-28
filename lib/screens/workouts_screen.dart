import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';

class WorkoutsScreen extends StatefulWidget {
  final int year;
  const WorkoutsScreen({super.key, required this.year});

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  final _db = DbHelper.instance;
  final _setsCtrl = TextEditingController(text: '4');
  final _repsCtrl = TextEditingController(text: '20');
  final _weightCtrl = TextEditingController(text: '0');
  final _customExerciseCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _exercise = 'Отжимания';
  String _chartFilter = 'Отжимания';
  List<WorkoutEntry> _workouts = [];
  bool _loading = true;

  static const _defaultExercises = ['Отжимания', 'Подтягивания', 'Жим лёжа', 'Приседания', 'Становая тяга', 'Брусья', 'Пресс', 'Свой вариант...'];
  static const _monthsShort = ['Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'];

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

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await _db.getWorkouts(year: widget.year);
    if (!mounted) return;
    setState(() {
      _workouts = list;
      _loading = false;
    });
  }

  Future<void> _addWorkout() async {
    final exName = _exercise == 'Свой вариант...' ? _customExerciseCtrl.text.trim() : _exercise;
    final sets = int.tryParse(_setsCtrl.text.trim()) ?? 0;
    final reps = int.tryParse(_repsCtrl.text.trim()) ?? 0;
    final weight = double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
    if (exName.isEmpty || sets <= 0 || reps <= 0) return;

    final dateKey = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    await _db.addWorkout(WorkoutEntry(date: dateKey, exercise: exName, sets: sets, reps: reps, weightKg: weight));
    _customExerciseCtrl.clear();
    await _load();
  }

  Future<void> _deleteWorkout(int id) async {
    await _db.deleteWorkout(id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final allExercises = {..._defaultExercises.where((e) => e != 'Свой вариант...'), ..._workouts.map((w) => w.exercise)}.toList();

    final totals = <String, ({int reps, double maxWeight, double tonnage})>{};
    for (final w in _workouts) {
      final prev = totals[w.exercise];
      totals[w.exercise] = (
        reps: (prev?.reps ?? 0) + w.totalReps,
        maxWeight: (prev?.maxWeight ?? 0) > w.weightKg ? prev!.maxWeight : w.weightKg,
        tonnage: (prev?.tonnage ?? 0) + w.tonnage,
      );
    }

    final monthlyBars = List.generate(12, (idx) {
      final mPrefix = '${widget.year}-${(idx + 1).toString().padLeft(2, '0')}-';
      final sum = _workouts
          .where((w) => w.date.startsWith(mPrefix) && (_chartFilter == 'ALL' || w.exercise == _chartFilter))
          .fold<int>(0, (acc, w) => acc + w.totalReps);
      return ChartBarItem(_monthsShort[idx], sum.toDouble(), color: AppColors.accentGreen);
    });

    final totalWorkouts = _workouts.length;
    final totalSets = _workouts.fold<int>(0, (s, w) => s + w.sets);
    final totalTonnage = _workouts.fold<double>(0, (s, w) => s + w.tonnage);
    final lastWorkout = _workouts.isNotEmpty ? _workouts.first : null;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // 3-Tile Bento Summary (Lift AI / Dropset style)
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: AppColors.glassCard(),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Тренировок', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Text('$totalWorkouts', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                decoration: AppColors.glassCard(),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Подходов', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Text('$totalSets', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                decoration: AppColors.glassCard(highlight: true),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Тоннаж (кг)', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Text(totalTonnage.toStringAsFixed(0), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.dynamicAccent)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Записать тренировку', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        Text('Фиксируй подходы, повторения и рабочий вес для отслеживания прогресса',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                    if (lastWorkout != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.replay, size: 16),
                        label: Text('Повторить: ${lastWorkout.exercise}'),
                        onPressed: () async {
                          final n = DateTime.now();
                          final today = '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
                          await _db.addWorkout(WorkoutEntry(
                            date: today,
                            exercise: lastWorkout.exercise,
                            sets: lastWorkout.sets,
                            reps: lastWorkout.reps,
                            weightKg: lastWorkout.weightKg,
                          ));
                          await _load();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text('${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setState(() => _selectedDate = picked);
                      },
                    ),
                    DropdownButton<String>(
                      value: _exercise,
                      dropdownColor: AppColors.bgElevated,
                      items: _defaultExercises.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _exercise = v);
                      },
                    ),
                    if (_exercise == 'Свой вариант...')
                      SizedBox(width: 180, child: TextField(controller: _customExerciseCtrl, decoration: const InputDecoration(labelText: 'Название упражнения'))),
                    SizedBox(width: 95, child: TextField(controller: _setsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Подходы'))),
                    SizedBox(width: 105, child: TextField(controller: _repsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Повторения'))),
                    SizedBox(
                      width: 105,
                      child: TextField(
                        controller: _weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Вес (кг)'),
                      ),
                    ),
                    FilledButton.icon(onPressed: _addWorkout, icon: const Icon(Icons.add), label: const Text('Записать')),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Годовой прогресс (${widget.year})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    DropdownButton<String>(
                      value: allExercises.contains(_chartFilter) || _chartFilter == 'ALL' ? _chartFilter : 'ALL',
                      dropdownColor: AppColors.bgElevated,
                      items: [
                        const DropdownMenuItem(value: 'ALL', child: Text('Все упражнения')),
                        ...allExercises.map((e) => DropdownMenuItem(value: e, child: Text(e))),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _chartFilter = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SimpleBarChart(items: monthlyBars),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Рекорды и годовые итоги', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                if (totals.isEmpty)
                  const Text('За этот год записей пока нет.', style: TextStyle(color: AppColors.textSecondary))
                else
                  ...totals.entries.map((e) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: AppColors.bgDeep, borderRadius: BorderRadius.circular(10)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                            Text('Всего: ${e.value.reps} повт.', style: const TextStyle(color: AppColors.accentGreen)),
                            const SizedBox(width: 14),
                            Text('Макс. вес: ${e.value.maxWeight} кг', style: const TextStyle(color: AppColors.textSecondary)),
                          ],
                        ),
                      )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Последние тренировки', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                ..._workouts.take(20).map((w) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${w.exercise} • ${w.sets}×${w.reps}${w.weightKg > 0 ? ' (${w.weightKg} кг)' : ''}'),
                      subtitle: Text('${w.date} • Итого ${w.totalReps} повт.', style: const TextStyle(color: AppColors.textSecondary)),
                      trailing: IconButton(icon: const Icon(Icons.close, size: 17, color: AppColors.textSecondary), onPressed: () => _deleteWorkout(w.id!)),
                    )),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
