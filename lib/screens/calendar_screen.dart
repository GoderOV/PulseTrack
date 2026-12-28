import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

enum CalendarViewMode { day, week, month }

class CalendarScreen extends StatefulWidget {
  final int year;
  final int month;
  final bool embedded;

  const CalendarScreen({super.key, required this.year, required this.month, this.embedded = false});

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

  CalendarViewMode _viewMode = CalendarViewMode.month;
  late DateTime _selectedDate;
  Map<String, List<CalendarTask>> _tasksByDate = {};
  Map<String, SleepLevel> _sleepYear = {};
  int _waterMl = 0;
  bool _loading = true;

  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = (now.year == widget.year && now.month == widget.month)
        ? now
        : DateTime(widget.year, widget.month, 1);
    _loadAll();
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year || oldWidget.month != widget.month) {
      _selectedDate = DateTime(widget.year, widget.month, 1);
      _loadAll();
    }
  }

  String _keyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final sleepYear = await _db.getSleepForYear(widget.year);

    // Load tasks for all days of the current month (and surrounding week days)
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final tasksMap = <String, List<CalendarTask>>{};
    for (int d = 1; d <= daysInMonth; d++) {
      final key = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      final list = await _db.getTasksForDate(key);
      if (list.isNotEmpty) tasksMap[key] = list;
    }

    final selKey = _keyOf(_selectedDate);
    if (!tasksMap.containsKey(selKey)) {
      tasksMap[selKey] = await _db.getTasksForDate(selKey);
    }

    final water = await _db.getWaterForDate(selKey);
    final nutrition = await _db.getNutritionForDate(selKey);

    if (!mounted) return;
    setState(() {
      _sleepYear = sleepYear;
      _tasksByDate = tasksMap;
      _waterMl = water;
      _kcalCtrl.text = nutrition?.calories.toString() ?? '';
      _protCtrl.text = nutrition?.protein.toString() ?? '';
      _fatCtrl.text = nutrition?.fat.toString() ?? '';
      _carbCtrl.text = nutrition?.carbs.toString() ?? '';
      _loading = false;
    });
  }

  Future<void> _selectDay(DateTime d) async {
    final key = _keyOf(d);
    final tasks = await _db.getTasksForDate(key);
    final water = await _db.getWaterForDate(key);
    final nutrition = await _db.getNutritionForDate(key);
    if (!mounted) return;
    setState(() {
      _selectedDate = d;
      _tasksByDate[key] = tasks;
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
    await _db.addCalendarTask(CalendarTask(date: _keyOf(_selectedDate), title: title));
    _taskCtrl.clear();
    await _selectDay(_selectedDate);
  }

  Future<void> _saveNutrition() async {
    await _db.upsertNutrition(NutritionLog(
      date: _keyOf(_selectedDate),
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

    final selKey = _keyOf(_selectedDate);
    final nowKey = _keyOf(DateTime.now());
    final selectedTasks = _tasksByDate[selKey] ?? [];

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: AppColors.glassCard(),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  const Text('Календарь и планировщик', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  SegmentedButton<CalendarViewMode>(
                    segments: const [
                      ButtonSegment(value: CalendarViewMode.day, label: Text('День')),
                      ButtonSegment(value: CalendarViewMode.week, label: Text('Неделя')),
                      ButtonSegment(value: CalendarViewMode.month, label: Text('Месяц')),
                    ],
                    selected: {_viewMode},
                    onSelectionChanged: (s) => setState(() => _viewMode = s.first),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_viewMode == CalendarViewMode.month) _buildMonthGrid(selKey, nowKey),
              if (_viewMode == CalendarViewMode.week) _buildWeekColumns(selKey, nowKey),
              if (_viewMode == CalendarViewMode.day)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => _selectDay(_selectedDate.subtract(const Duration(days: 1))),
                      ),
                      Text(
                        '$selKey (${_weekdays[(_selectedDate.weekday - 1) % 7]})',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.accentPeach),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => _selectDay(_selectedDate.add(const Duration(days: 1))),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Selected Day Inspector (Notion/Todoist style)
        Container(
          decoration: AppColors.glassCard(highlight: true),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  Text('План дня: $selKey', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Wrap(
                    spacing: 8,
                    children: [
                      Chip(
                        avatar: Icon(Icons.bedtime, size: 15, color: _sleepYear[selKey]?.color ?? AppColors.textSecondary),
                        label: Text('Сон: ${_sleepYear[selKey]?.subtitle ?? 'не отмечен'}', style: const TextStyle(fontSize: 12)),
                      ),
                      Chip(
                        avatar: const Icon(Icons.water_drop, size: 15, color: AppColors.accentPeach),
                        label: Text('Вода: $_waterMl мл', style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taskCtrl,
                      onSubmitted: (_) => _addTask(),
                      decoration: const InputDecoration(hintText: 'Добавить задачу, тренировку или событие на день...'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(onPressed: _addTask, child: const Text('Добавить')),
                ],
              ),
              const SizedBox(height: 10),
              if (selectedTasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('На этот день задач нет.', style: TextStyle(color: AppColors.textSecondary)),
                )
              else
                ...selectedTasks.map((t) => CheckboxListTile(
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
                          await _selectDay(_selectedDate);
                        },
                      ),
                      onChanged: (v) async {
                        await _db.toggleCalendarTask(t.id!, v ?? false);
                        await _selectDay(_selectedDate);
                      },
                    )),
              const Divider(height: 24),
              const Text('Питание за день (опционально: Ккал и БЖУ)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(width: 95, child: TextField(controller: _kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ккал'))),
                  SizedBox(width: 88, child: TextField(controller: _protCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Белки (г)'))),
                  SizedBox(width: 88, child: TextField(controller: _fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Жиры (г)'))),
                  SizedBox(width: 92, child: TextField(controller: _carbCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Углев. (г)'))),
                  OutlinedButton(onPressed: _saveNutrition, child: const Text('Сохранить КБЖУ')),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    if (widget.embedded) return content;
    return ListView(padding: const EdgeInsets.all(20), children: [content]);
  }

  Widget _buildMonthGrid(String selKey, String nowKey) {
    final firstDay = DateTime(widget.year, widget.month, 1);
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final leadingEmpty = (firstDay.weekday - 1) % 7;

    return Column(
      children: [
        Row(
          children: _weekdays
              .map((d) => Expanded(child: Center(child: Text(d, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)))))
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
            childAspectRatio: 1.15,
          ),
          itemCount: leadingEmpty + daysInMonth,
          itemBuilder: (_, idx) {
            if (idx < leadingEmpty) return const SizedBox.shrink();
            final day = idx - leadingEmpty + 1;
            final dt = DateTime(widget.year, widget.month, day);
            final key = _keyOf(dt);
            final isSelected = key == selKey;
            final isToday = key == nowKey;
            final sleepLvl = _sleepYear[key];
            final tasks = _tasksByDate[key] ?? [];

            return InkWell(
              onTap: () => _selectDay(dt),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.accentPeach.withOpacity(0.18)
                      : AppColors.bgDeep.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.accentPeach
                        : (isToday ? AppColors.accentMint : AppColors.borderMuted.withOpacity(0.35)),
                    width: isSelected || isToday ? 1.4 : 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isToday ? AppColors.accentPeach : AppColors.textPrimary,
                          ),
                        ),
                        if (sleepLvl != null)
                          Container(width: 7, height: 7, decoration: BoxDecoration(color: sleepLvl.color, shape: BoxShape.circle)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ...tasks.take(2).map((t) => Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: t.isDone ? AppColors.bgElevated.withOpacity(0.45) : AppColors.accentEmerald.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              decoration: t.isDone ? TextDecoration.lineThrough : null,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        )),
                    if (tasks.length > 2)
                      Text('+${tasks.length - 2}', style: const TextStyle(fontSize: 9, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWeekColumns(String selKey, String nowKey) {
    final monday = _selectedDate.subtract(Duration(days: (_selectedDate.weekday - 1) % 7));
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: () => _selectDay(_selectedDate.subtract(const Duration(days: 7))),
              icon: const Icon(Icons.chevron_left, size: 18),
              label: const Text('Пред. неделя'),
            ),
            TextButton(
              onPressed: () => _selectDay(DateTime.now()),
              child: const Text('Сегодня'),
            ),
            TextButton.icon(
              onPressed: () => _selectDay(_selectedDate.add(const Duration(days: 7))),
              icon: const Icon(Icons.chevron_right, size: 18),
              label: const Text('След. неделя'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 165,
          child: Row(
            children: weekDays.map((dt) {
              final key = _keyOf(dt);
              final isSelected = key == selKey;
              final isToday = key == nowKey;
              final tasks = _tasksByDate[key] ?? [];
              final sleepLvl = _sleepYear[key];

              return Expanded(
                child: InkWell(
                  onTap: () => _selectDay(dt),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.accentPeach.withOpacity(0.18) : AppColors.bgDeep.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? AppColors.accentPeach : (isToday ? AppColors.accentMint : AppColors.borderMuted.withOpacity(0.35)),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${dt.day} ${_weekdays[(dt.weekday - 1) % 7]}',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: isToday ? AppColors.accentPeach : AppColors.textPrimary)),
                            if (sleepLvl != null)
                              Container(width: 7, height: 7, decoration: BoxDecoration(color: sleepLvl.color, shape: BoxShape.circle)),
                          ],
                        ),
                        const Divider(height: 10),
                        Expanded(
                          child: ListView(
                            children: tasks
                                .map((t) => Container(
                                      margin: const EdgeInsets.only(bottom: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: t.isDone ? AppColors.bgElevated.withOpacity(0.4) : AppColors.accentEmerald.withOpacity(0.75),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        t.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 10, decoration: t.isDone ? TextDecoration.lineThrough : null),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
