import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/info_button.dart';
import '../widgets/talmo_ui.dart';

enum CalendarViewMode { day, week, month }

/// Spacious, Google Calendar-inspired planner with timed events, color labels,
/// undo delete toast, and clean KBZhU summary.
class CalendarScreen extends StatefulWidget {
  final int year;
  final int month;
  final VoidCallback? onOpenNutrition;

  const CalendarScreen({super.key, required this.year, required this.month, this.onOpenNutrition});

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
  String _filterMode = 'all'; // 'all' | 'event' | 'task' | 'urgent'
  late DateTime _selectedDate;
  Map<String, List<CalendarTask>> _tasksByDate = {};
  Map<String, SleepLevel> _sleepYear = {};
  int _waterMl = 0;
  bool _loading = true;

  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
  static const _monthsGen = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
  static const _eventColors = [
    (label: 'Задача', value: 0xFFA8322B, type: 'task'),
    (label: 'Мероприятие', value: 0xFF355C8A, type: 'event'),
    (label: 'Тренировка', value: 0xFF247A48, type: 'workout'),
    (label: 'Дедлайн', value: 0xFF9A6500, type: 'deadline'),
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = (now.year == widget.year && now.month == widget.month) ? now : DateTime(widget.year, widget.month, 1);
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

  @override
  void dispose() {
    _taskCtrl.dispose();
    _kcalCtrl.dispose();
    _protCtrl.dispose();
    _fatCtrl.dispose();
    _carbCtrl.dispose();
    super.dispose();
  }

  String _keyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final sleepYear = await _db.getSleepForYear(widget.year);
    final tasksMap = await _db.getTasksForMonthMap(widget.year, widget.month);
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

  Future<void> _quickAddTask() async {
    final title = _taskCtrl.text.trim();
    if (title.isEmpty) return;
    await _db.addCalendarTask(CalendarTask(date: _keyOf(_selectedDate), title: title));
    _taskCtrl.clear();
    await _selectDay(_selectedDate);
  }

  Future<void> _openAddEventDialog() async {
    final c = PlannerColors.of(context);
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final startCtrl = TextEditingController(text: '10:00');
    final endCtrl = TextEditingController(text: '11:00');
    final labelCtrl = TextEditingController();
    bool allDay = false;
    int priority = 2;
    String recurrence = 'none';
    var chosen = _eventColors[1];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: c.surface,
          title: Text('Новое событие (${_selectedDate.day} ${_monthsGen[_selectedDate.month - 1]})', style: TextStyle(color: c.ink, fontSize: 16.5)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Название события / задачи')),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _eventColors.map((ec) {
                      final sel = chosen.type == ec.type;
                      return ChoiceChip(
                        avatar: Container(width: 10, height: 10, decoration: BoxDecoration(color: Color(ec.value), shape: BoxShape.circle)),
                        label: Text(ec.label, style: const TextStyle(fontSize: 12)),
                        selected: sel,
                        onSelected: (_) => setS(() => chosen = ec),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Text('Приоритет (Todoist):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [(1, 'Низкий'), (2, 'Средний'), (3, 'Высокий'), (4, 'Срочный')].map((p) {
                      return ChoiceChip(
                        label: Text(p.$2, style: const TextStyle(fontSize: 11.5)),
                        selected: priority == p.$1,
                        onSelected: (_) => setS(() => priority = p.$1),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: [('none', 'Без повтора'), ('daily', 'Каждый день'), ('weekly', 'Каждую нед.'), ('monthly', 'Каждый мес.')].map((r) {
                      return ChoiceChip(
                        label: Text(r.$2, style: const TextStyle(fontSize: 11.5)),
                        selected: recurrence == r.$1,
                        onSelected: (_) => setS(() => recurrence = r.$1),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Весь день', style: TextStyle(fontSize: 13.5, color: c.ink)),
                    value: allDay,
                    onChanged: (v) => setS(() => allDay = v),
                  ),
                  if (!allDay)
                    Row(children: [
                      Expanded(child: TextField(controller: startCtrl, decoration: const InputDecoration(labelText: 'Начало (ЧЧ:ММ)'))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: endCtrl, decoration: const InputDecoration(labelText: 'Конец (ЧЧ:ММ)'))),
                    ]),
                  const SizedBox(height: 10),
                  TextField(controller: labelCtrl, decoration: const InputDecoration(labelText: 'Метка / категория (напр. Учёба, Встреча)')),
                  const SizedBox(height: 10),
                  TextField(controller: noteCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Заметка (необязательно)')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Создать')),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await _db.addCalendarTask(CalendarTask(
        date: _keyOf(_selectedDate),
        title: titleCtrl.text.trim(),
        note: noteCtrl.text.trim(),
        startTime: allDay ? '' : startCtrl.text.trim(),
        endTime: allDay ? '' : endCtrl.text.trim(),
        eventType: chosen.type,
        colorValue: chosen.value,
        priority: priority,
        recurrence: recurrence,
        label: labelCtrl.text.trim(),
      ));
      await _selectDay(_selectedDate);
    }
  }

  Future<void> _saveNutrition() async {
    await _db.upsertNutrition(NutritionLog(
      date: _keyOf(_selectedDate),
      calories: int.tryParse(_kcalCtrl.text.trim()) ?? 0,
      protein: int.tryParse(_protCtrl.text.trim()) ?? 0,
      fat: int.tryParse(_fatCtrl.text.trim()) ?? 0,
      carbs: int.tryParse(_carbCtrl.text.trim()) ?? 0,
    ));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('КБЖУ сохранено')));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final selKey = _keyOf(_selectedDate);
    final nowKey = _keyOf(DateTime.now());
    final rawDayTasks = _tasksByDate[selKey] ?? [];
    final selectedTasks = rawDayTasks.where((t) {
      if (_filterMode == 'event') return t.eventType == 'event' || t.isTimed;
      if (_filterMode == 'task') return t.eventType == 'task';
      if (_filterMode == 'urgent') return t.priority >= 3;
      return true;
    }).toList();
    final narrow = MediaQuery.of(context).size.width < 980;

    final leftCalendarCard = Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text('Сетка расписания', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink)),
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
          if (_viewMode == CalendarViewMode.day) _buildDayTimeline(c, selectedTasks),
        ],
      ),
    );

    final rightDayPanel = Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_selectedDate.day} ${_monthsGen[_selectedDate.month - 1]}',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.ink),
                ),
              ),
              FilledButton.icon(
                onPressed: _openAddEventDialog,
                icon: const Icon(Icons.event_outlined, size: 15),
                label: const Text('Событие'),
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
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: _sleepYear[selKey]?.color ?? c.muted, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(_sleepYear[selKey]?.title ?? 'Сон: —', style: TextStyle(fontSize: 11.8, color: c.ink, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.water_drop, size: 13, color: Color(0xFF4A8FE7)),
                    const SizedBox(width: 4),
                    Text('$_waterMl мл', style: TextStyle(fontSize: 11.8, color: c.ink, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _taskCtrl,
                  onSubmitted: (_) => _quickAddTask(),
                  style: TextStyle(fontSize: 13, color: c.ink),
                  decoration: const InputDecoration(hintText: 'Быстрая задача...', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _quickAddTask, child: const Text('+')),
            ],
          ),
          const SizedBox(height: 14),
          if (selectedTasks.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(14)),
              child: Text('Свободный день — нажмите «Событие» или добавьте задачу выше.', style: TextStyle(fontSize: 12.5, color: c.muted)),
            )
          else
            ...selectedTasks.map((t) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border(left: BorderSide(color: Color(t.colorValue), width: 3.5)),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () async {
                          await _db.toggleCalendarTask(t.id!, !t.isDone);
                          await _selectDay(_selectedDate);
                        },
                        child: Container(
                          width: 19,
                          height: 19,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: t.isDone ? c.good : Colors.transparent,
                            border: Border.all(color: t.isDone ? c.good : Color(t.colorValue), width: 1.7),
                          ),
                          child: t.isDone ? const Icon(Icons.check, size: 11, color: Colors.white) : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.title,
                              style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.w600, decoration: t.isDone ? TextDecoration.lineThrough : null, color: t.isDone ? c.muted : c.ink),
                            ),
                            if (t.startTime.isNotEmpty || t.note.isNotEmpty)
                              Text(
                                '${t.startTime.isNotEmpty ? '${t.startTime}${t.endTime.isNotEmpty ? '–${t.endTime}' : ''}' : ''}${t.startTime.isNotEmpty && t.note.isNotEmpty ? ' · ' : ''}${t.note}',
                                style: TextStyle(fontSize: 11.2, color: c.muted),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 16, color: c.muted),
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
                                      startTime: deleted.startTime,
                                      endTime: deleted.endTime,
                                      eventType: deleted.eventType,
                                      colorValue: deleted.colorValue,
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
          Divider(height: 28, color: c.border),
          Row(
            children: [
              Text('Питание (КБЖУ)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              if (widget.onOpenNutrition != null)
                TextButton(onPressed: widget.onOpenNutrition, child: const Text('По продуктам →')),
            ],
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ккал', isDense: true))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _protCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Б (г)', isDense: true))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ж (г)', isDense: true))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _carbCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'У (г)', isDense: true))),
          ]),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: _saveNutrition, child: const Text('Сохранить КБЖУ'))),
        ],
      ),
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
                  title: 'Календарь',
                  subtitle: 'Задачи, мероприятия со временем, приоритеты Todoist, повторы и экспорт .ics',
                  infoButton: const InfoIconButton(
                    title: 'Календарь и мероприятия',
                    summary: 'Планировщик в духе Google Calendar и Todoist: добавляйте задачи или события со временем, приоритетом, меткой и повторением.',
                    howToUse: [
                      'Нажмите «+ Мероприятие» вверху или в правой панели, чтобы задать время, категорию, приоритет и повтор.',
                      'Переключайте вид «День / Неделя / Месяц» и фильтруйте задачи по типу и срочности.',
                      'Для переноса из Google Calendar используйте «Экспорт / Импорт .ics» в Настройках.',
                    ],
                  ),
                  trailing: FilledButton.icon(
                    onPressed: _openAddEventDialog,
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text('Добавить мероприятие'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [('all', 'Все'), ('event', 'Мероприятия'), ('task', 'Задачи'), ('urgent', 'Важные / Срочные')].map((f) {
                      return ChoiceChip(
                        label: Text(f.$2, style: const TextStyle(fontSize: 12)),
                        selected: _filterMode == f.$1,
                        onSelected: (_) => setState(() => _filterMode = f.$1),
                      );
                    }).toList(),
                  ),
                ),
                narrow
                    ? Column(children: [leftCalendarCard, const SizedBox(height: 16), rightDayPanel])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 60, child: leftCalendarCard),
                          const SizedBox(width: 16),
                          Expanded(flex: 40, child: rightDayPanel),
                        ],
                      ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthGrid(PlannerColors c, String selKey, String nowKey) {
    final firstDay = DateTime(widget.year, widget.month, 1);
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final leadingEmpty = (firstDay.weekday - 1) % 7;

    return Column(
      children: [
        Row(
          children: _weekdays
              .map((d) => Expanded(child: Center(child: Text(d, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w600)))))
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
            childAspectRatio: 1.05,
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
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isSelected ? c.surfaceAlt : c.bg.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? c.ink : (isToday ? c.bad : c.border),
                    width: isSelected || isToday ? 1.8 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('$day', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isToday ? c.bad : c.ink)),
                        if (sleepLvl != null) Container(width: 7, height: 7, decoration: BoxDecoration(color: sleepLvl.color, shape: BoxShape.circle)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ...tasks.take(2).map((t) => Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Color(t.colorValue).withOpacity(0.18),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${t.startTime.isNotEmpty ? '${t.startTime} ' : ''}${t.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 9.2, color: c.ink, fontWeight: FontWeight.w500, decoration: t.isDone ? TextDecoration.lineThrough : null),
                          ),
                        )),
                    if (tasks.length > 2) Text('+${tasks.length - 2} ещё', style: TextStyle(fontSize: 9, color: c.muted, fontWeight: FontWeight.w600)),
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
      height: 290,
      child: Row(
        children: weekDays.map((dt) {
          final key = _keyOf(dt);
          final isSelected = key == selKey;
          final tasks = _tasksByDate[key] ?? [];
          final sleepLvl = _sleepYear[key];
          return Expanded(
            child: InkWell(
              onTap: () => _selectDay(dt),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isSelected ? c.surfaceAlt : c.bg.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isSelected ? c.ink : c.border, width: isSelected ? 1.6 : 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${dt.day} ${_weekdays[(dt.weekday - 1) % 7]}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.ink)),
                        if (sleepLvl != null) Container(width: 7, height: 7, decoration: BoxDecoration(color: sleepLvl.color, shape: BoxShape.circle)),
                      ],
                    ),
                    Divider(height: 12, color: c.border),
                    Expanded(
                      child: ListView(
                        children: tasks.map((t) => Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                              decoration: BoxDecoration(color: Color(t.colorValue).withOpacity(0.18), borderRadius: BorderRadius.circular(5)),
                              child: Text('${t.startTime.isNotEmpty ? '${t.startTime} ' : ''}${t.title}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: c.ink)),
                            )).toList(),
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

  Widget _buildDayTimeline(PlannerColors c, List<CalendarTask> tasks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(icon: Icon(Icons.chevron_left, color: c.ink), onPressed: () => _selectDay(_selectedDate.subtract(const Duration(days: 1)))),
            Text('${_selectedDate.day} ${_monthsGen[_selectedDate.month - 1]} (${_weekdays[(_selectedDate.weekday - 1) % 7]})', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink)),
            IconButton(icon: Icon(Icons.chevron_right, color: c.ink), onPressed: () => _selectDay(_selectedDate.add(const Duration(days: 1)))),
          ],
        ),
        const SizedBox(height: 8),
        for (int hour = 7; hour <= 23; hour++)
          Builder(builder: (_) {
            final prefix = '${hour.toString().padLeft(2, '0')}:';
            final hourEvents = tasks.where((t) => t.startTime.startsWith(prefix)).toList();
            return Container(
              constraints: const BoxConstraints(minHeight: 34),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 48, child: Text('${hour.toString().padLeft(2, '0')}:00', style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w600))),
                  Expanded(
                    child: hourEvents.isEmpty
                        ? const SizedBox.shrink()
                        : Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: hourEvents.map((e) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: Color(e.colorValue).withOpacity(0.2), borderRadius: BorderRadius.circular(8), border: Border.all(color: Color(e.colorValue).withOpacity(0.5))),
                                  child: Text('${e.startTime}${e.endTime.isNotEmpty ? '–${e.endTime}' : ''} · ${e.title}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.ink)),
                                )).toList(),
                          ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
