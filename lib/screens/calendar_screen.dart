import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

enum CalendarViewMode { day, week, month }

/// 1:1 port of the 2-column split Calendar screen (68% Month Grid / 32% Day Panel) from @10019.8 Reel.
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
  static const _monthsGen = [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'
  ];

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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('КБЖУ сохранено')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final selKey = _keyOf(_selectedDate);
    final nowKey = _keyOf(DateTime.now());
    final selectedTasks = _tasksByDate[selKey] ?? [];
    final narrow = MediaQuery.of(context).size.width < 920;

    final leftCalendarCard = Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text('Календарь', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.ink)),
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
          if (_viewMode == CalendarViewMode.month) _buildMonthGrid(c, selKey, nowKey),
          if (_viewMode == CalendarViewMode.week) _buildWeekColumns(c, selKey, nowKey),
          if (_viewMode == CalendarViewMode.day)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(icon: Icon(Icons.chevron_left, color: c.ink), onPressed: () => _selectDay(_selectedDate.subtract(const Duration(days: 1)))),
                  Text(
                    '${_selectedDate.day} ${_monthsGen[_selectedDate.month - 1]} (${_weekdays[(_selectedDate.weekday - 1) % 7]})',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink),
                  ),
                  IconButton(icon: Icon(Icons.chevron_right, color: c.ink), onPressed: () => _selectDay(_selectedDate.add(const Duration(days: 1)))),
                ],
              ),
            ),
        ],
      ),
    );

    final rightDayPanel = Container(
      decoration: c.card(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_selectedDate.day} ${_monthsGen[_selectedDate.month - 1]}',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink),
              ),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: c.pillBg, shape: BoxShape.circle),
                child: Icon(Icons.add, size: 15, color: c.pillFg),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 7, height: 7, decoration: BoxDecoration(color: _sleepYear[selKey]?.color ?? c.muted, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(_sleepYear[selKey]?.subtitle ?? 'Сон: —', style: TextStyle(fontSize: 11.5, color: c.ink)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.water_drop, size: 12, color: PlannerColors.sky),
                    const SizedBox(width: 4),
                    Text('$_waterMl мл', style: TextStyle(fontSize: 11.5, color: c.ink)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Задачи', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _taskCtrl,
                  onSubmitted: (_) => _addTask(),
                  style: TextStyle(fontSize: 13, color: c.ink),
                  decoration: const InputDecoration(hintText: 'Новое дело...', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _addTask, child: const Text('+')),
            ],
          ),
          const SizedBox(height: 10),
          if (selectedTasks.isEmpty)
            Text('Свободный день — задач нет', style: TextStyle(fontSize: 12.5, color: c.muted))
          else
            ...selectedTasks.map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () async {
                          await _db.toggleCalendarTask(t.id!, !t.isDone);
                          await _selectDay(_selectedDate);
                        },
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: t.isDone ? PlannerColors.olive : Colors.transparent,
                            border: Border.all(color: t.isDone ? PlannerColors.olive : PlannerColors.coral, width: 1.6),
                          ),
                          child: t.isDone ? const Icon(Icons.check, size: 11, color: Colors.white) : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          t.title,
                          style: TextStyle(
                            fontSize: 13,
                            decoration: t.isDone ? TextDecoration.lineThrough : null,
                            color: t.isDone ? c.muted : c.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 15, color: c.muted),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () async {
                          final deleted = t;
                          await _db.deleteCalendarTask(t.id!);
                          await _selectDay(_selectedDate);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Удалено: ${deleted.title}'),
                                action: SnackBarAction(
                                  label: 'Отменить',
                                  onPressed: () async {
                                    await _db.addCalendarTask(CalendarTask(
                                      date: deleted.date,
                                      title: deleted.title,
                                      isDone: deleted.isDone,
                                      note: deleted.note,
                                    ));
                                    await _selectDay(_selectedDate);
                                  },
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                )),
          const Divider(height: 28),
          Text('Питание (КБЖУ)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(width: 78, child: TextField(controller: _kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ккал', isDense: true))),
              SizedBox(width: 68, child: TextField(controller: _protCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Б (г)', isDense: true))),
              SizedBox(width: 68, child: TextField(controller: _fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ж (г)', isDense: true))),
              SizedBox(width: 68, child: TextField(controller: _carbCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'У (г)', isDense: true))),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: _saveNutrition, child: const Text('Сохранить КБЖУ'))),
        ],
      ),
    );

    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: narrow
            ? Column(children: [leftCalendarCard, const SizedBox(height: 14), rightDayPanel])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 68, child: leftCalendarCard),
                  const SizedBox(width: 14),
                  Expanded(flex: 32, child: rightDayPanel),
                ],
              ),
      ),
    );

    if (widget.embedded) return body;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 90), children: [body]);
  }

  Widget _buildMonthGrid(PlannerColors c, String selKey, String nowKey) {
    final firstDay = DateTime(widget.year, widget.month, 1);
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final leadingEmpty = (firstDay.weekday - 1) % 7;

    return Column(
      children: [
        Row(
          children: _weekdays
              .map((d) => Expanded(child: Center(child: Text(d, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w500)))))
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
                  color: isSelected ? c.surfaceAlt : c.bg.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? c.ink : (isToday ? PlannerColors.coral : c.border),
                    width: isSelected || isToday ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('$day', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isToday ? PlannerColors.coral : c.ink)),
                        if (sleepLvl != null) Container(width: 6, height: 6, decoration: BoxDecoration(color: sleepLvl.color, shape: BoxShape.circle)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ...tasks.take(2).map((t) => Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: t.isDone ? PlannerColors.olive.withOpacity(0.22) : PlannerColors.coral.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: c.ink,
                              decoration: t.isDone ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        )),
                    if (tasks.length > 2) Text('+${tasks.length - 2}', style: TextStyle(fontSize: 9, color: c.muted)),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWeekColumns(PlannerColors c, String selKey, String nowKey) {
    final monday = _selectedDate.subtract(Duration(days: (_selectedDate.weekday - 1) % 7));
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));

    return SizedBox(
      height: 220,
      child: Row(
        children: weekDays.map((dt) {
          final key = _keyOf(dt);
          final isSelected = key == selKey;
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
                  color: isSelected ? c.surfaceAlt : c.bg.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isSelected ? c.ink : c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${dt.day} ${_weekdays[(dt.weekday - 1) % 7]}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.ink)),
                        if (sleepLvl != null) Container(width: 6, height: 6, decoration: BoxDecoration(color: sleepLvl.color, shape: BoxShape.circle)),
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
                                    color: t.isDone ? PlannerColors.olive.withOpacity(0.22) : PlannerColors.coral.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: c.ink)),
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
    );
  }
}
