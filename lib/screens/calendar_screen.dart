import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class CalendarScreen extends StatefulWidget {
  final int year;
  final int month;
  const CalendarScreen({super.key, required this.year, required this.month});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final _db = DbHelper.instance;
  final _taskCtrl = TextEditingController();
  final _kcalCtrl = TextEditingController();
  final _protCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _carbCtrl = TextEditingController();

  late String _selectedDateKey;
  Set<String> _taskDates = {};
  Map<String, SleepLevel> _sleepYear = {};
  List<CalendarTask> _tasks = [];
  int _waterMl = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDateKey = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${now.day.clamp(1, 28).toString().padLeft(2, '0')}';
    _loadMonthAndDay();
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year || oldWidget.month != widget.month) {
      _selectedDateKey = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-01';
      _loadMonthAndDay();
    }
  }

  Future<void> _loadMonthAndDay() async {
    setState(() => _loading = true);
    final taskDates = await _db.getTaskDatesForMonth(widget.year, widget.month);
    final sleepYear = await _db.getSleepForYear(widget.year);
    await _loadDayDetails();
    if (!mounted) return;
    setState(() {
      _taskDates = taskDates;
      _sleepYear = sleepYear;
      _loading = false;
    });
  }

  Future<void> _loadDayDetails() async {
    final tasks = await _db.getTasksForDate(_selectedDateKey);
    final water = await _db.getWaterForDate(_selectedDateKey);
    final nutrition = await _db.getNutritionForDate(_selectedDateKey);
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _waterMl = water;
      _kcalCtrl.text = nutrition?.calories.toString() ?? '';
      _protCtrl.text = nutrition?.protein.toString() ?? '';
      _fatCtrl.text = nutrition?.fat.toString() ?? '';
      _carbCtrl.text = nutrition?.carbs.toString() ?? '';
    });
  }

  Future<void> _addTask() async {
    final title = _taskCtrl.text.trim();
    if (title.isEmpty) return;
    await _db.addCalendarTask(CalendarTask(date: _selectedDateKey, title: title));
    _taskCtrl.clear();
    await _loadMonthAndDay();
  }

  Future<void> _saveNutrition() async {
    await _db.upsertNutrition(NutritionLog(
      date: _selectedDateKey,
      calories: int.tryParse(_kcalCtrl.text.trim()) ?? 0,
      protein: int.tryParse(_protCtrl.text.trim()) ?? 0,
      fat: int.tryParse(_fatCtrl.text.trim()) ?? 0,
      carbs: int.tryParse(_carbCtrl.text.trim()) ?? 0,
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Питание (КБЖУ) сохранено')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final firstDay = DateTime(widget.year, widget.month, 1);
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final leadingEmpty = (firstDay.weekday - 1) % 7;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Календарь дня (Задачи, сон, вода, питание)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Row(
                  children: const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс']
                      .map((d) => Expanded(child: Center(child: Text(d, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)))))
                      .toList(),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                    childAspectRatio: 1.35,
                  ),
                  itemCount: leadingEmpty + daysInMonth,
                  itemBuilder: (_, idx) {
                    if (idx < leadingEmpty) return const SizedBox.shrink();
                    final day = idx - leadingEmpty + 1;
                    final key = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                    final isSelected = key == _selectedDateKey;
                    final sleepLvl = _sleepYear[key];
                    final hasTasks = _taskDates.contains(key);

                    return InkWell(
                      onTap: () {
                        setState(() => _selectedDateKey = key);
                        _loadDayDetails();
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.accentBlue.withOpacity(0.24) : AppColors.bgDeep,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: isSelected ? AppColors.accentBlue : AppColors.borderMuted.withOpacity(0.35)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('$day', style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (sleepLvl != null)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                    decoration: BoxDecoration(color: sleepLvl.color, shape: BoxShape.circle),
                                  ),
                                if (hasTasks)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                    decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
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
                Text('Выбранный день: $_selectedDateKey', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Chip(
                      avatar: Icon(Icons.bedtime, size: 16, color: _sleepYear[_selectedDateKey]?.color ?? AppColors.textSecondary),
                      label: Text('Сон: ${_sleepYear[_selectedDateKey]?.subtitle ?? 'не отмечен'}'),
                    ),
                    Chip(
                      avatar: const Icon(Icons.water_drop, size: 16, color: AppColors.accentBlue),
                      label: Text('Вода: $_waterMl мл'),
                    ),
                  ],
                ),
                const Divider(height: 26),
                const Text('Задачи и планы на день', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _taskCtrl,
                        onSubmitted: (_) => _addTask(),
                        decoration: const InputDecoration(hintText: 'Добавить задачу, тренировку или заметку...'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(onPressed: _addTask, child: const Text('Добавить')),
                  ],
                ),
                const SizedBox(height: 10),
                if (_tasks.isEmpty)
                  const Text('На этот день задач нет.', style: TextStyle(color: AppColors.textSecondary))
                else
                  ..._tasks.map((t) => CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: t.isDone,
                        title: Text(
                          t.title,
                          style: TextStyle(
                            decoration: t.isDone ? TextDecoration.lineThrough : null,
                            color: t.isDone ? AppColors.textSecondary : AppColors.textPrimary,
                          ),
                        ),
                        secondary: IconButton(
                          icon: const Icon(Icons.close, size: 16, color: AppColors.textSecondary),
                          onPressed: () async {
                            await _db.deleteCalendarTask(t.id!);
                            await _loadMonthAndDay();
                          },
                        ),
                        onChanged: (v) async {
                          await _db.toggleCalendarTask(t.id!, v ?? false);
                          await _loadDayDetails();
                        },
                      )),
                const Divider(height: 26),
                const Text('Питание (опционально: Ккал и БЖУ)', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(width: 100, child: TextField(controller: _kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ккал'))),
                    SizedBox(width: 90, child: TextField(controller: _protCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Белки (г)'))),
                    SizedBox(width: 90, child: TextField(controller: _fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Жиры (г)'))),
                    SizedBox(width: 95, child: TextField(controller: _carbCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Углев. (г)'))),
                    OutlinedButton(onPressed: _saveNutrition, child: const Text('Сохранить КБЖУ')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
