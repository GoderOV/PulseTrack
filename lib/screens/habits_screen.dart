import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class HabitsScreen extends StatefulWidget {
  final int year;
  final int month;
  final bool embedded;

  const HabitsScreen({super.key, required this.year, required this.month, this.embedded = false});

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen> {
  final _db = DbHelper.instance;
  final _nameCtrl = TextEditingController();
  final _hScrollCtrl = ScrollController();

  String _category = 'Здоровье';
  bool _weekMode = true; // Default: compact current week without horizontal scroll
  int _selectedWeekOffset = 0;
  List<Habit> _habits = [];
  Map<String, Set<int>> _logs = {};
  bool _loading = true;

  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HabitsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year || oldWidget.month != widget.month) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final habits = await _db.getHabits();
    final logs = await _db.getHabitLogsForMonth(widget.year, widget.month);
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _logs = logs;
      _loading = false;
    });
  }

  Future<void> _addHabit() async {
    final text = _nameCtrl.text.trim();
    if (text.isEmpty) return;
    await _db.addHabit(Habit(name: text, category: _category));
    _nameCtrl.clear();
    await _load();
  }

  Future<void> _deleteHabit(int id) async {
    await _db.deleteHabit(id);
    await _load();
  }

  Future<void> _toggle(String dateKey, int habitId) async {
    final current = _logs[dateKey]?.contains(habitId) ?? false;
    await _db.toggleHabitLog(dateKey, habitId, !current);
    setState(() {
      final set = _logs.putIfAbsent(dateKey, () => <int>{});
      if (current) {
        set.remove(habitId);
      } else {
        set.add(habitId);
      }
    });
  }

  List<DateTime> _buildVisibleDays() {
    if (_weekMode) {
      final now = DateTime.now();
      final base = (now.year == widget.year && now.month == widget.month)
          ? now
          : DateTime(widget.year, widget.month, 1);
      final monday = base.subtract(Duration(days: (base.weekday - 1) % 7)).add(Duration(days: _selectedWeekOffset * 7));
      return List.generate(7, (i) => monday.add(Duration(days: i)));
    } else {
      final days = DateTime(widget.year, widget.month + 1, 0).day;
      return List.generate(days, (i) => DateTime(widget.year, widget.month, i + 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final visibleDays = _buildVisibleDays();
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final card = Container(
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
              const Text('Трекер привычек', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Неделя')),
                      ButtonSegment(value: false, label: Text('Весь месяц')),
                    ],
                    selected: {_weekMode},
                    onSelectionChanged: (s) => setState(() => _weekMode = s.first),
                  ),
                  if (_weekMode) ...[
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      tooltip: 'Предыдущая неделя',
                      onPressed: () => setState(() => _selectedWeekOffset--),
                    ),
                    IconButton(
                      icon: const Icon(Icons.today, size: 18),
                      tooltip: 'Текущая неделя',
                      onPressed: () => setState(() => _selectedWeekOffset = 0),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      tooltip: 'Следующая неделя',
                      onPressed: () => setState(() => _selectedWeekOffset++),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _nameCtrl,
                  onSubmitted: (_) => _addHabit(),
                  decoration: const InputDecoration(hintText: 'Новая привычка (напр. Без сахара)'),
                ),
              ),
              DropdownButton<String>(
                value: _category,
                dropdownColor: AppColors.bgElevated,
                items: const ['Здоровье', 'Питание', 'Вода', 'Спорт', 'Режим']
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              FilledButton.icon(onPressed: _addHabit, icon: const Icon(Icons.add, size: 18), label: const Text('Добавить')),
            ],
          ),
          const SizedBox(height: 16),
          if (_habits.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('Список привычек пуст. Добавьте первую выше.', style: TextStyle(color: AppColors.textSecondary)),
            )
          else
            Scrollbar(
              controller: _hScrollCtrl,
              thumbVisibility: !_weekMode,
              child: SingleChildScrollView(
                controller: _hScrollCtrl,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 10),
                child: DataTable(
                  columnSpacing: _weekMode ? 18 : 10,
                  headingRowHeight: 50,
                  headingRowColor: WidgetStateProperty.all(AppColors.bgElevated.withOpacity(0.55)),
                  columns: [
                    const DataColumn(label: Text('Привычка')),
                    for (final dt in visibleDays)
                      DataColumn(
                        label: Builder(builder: (_) {
                          final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                          final isToday = key == todayKey;
                          final wd = _weekdays[(dt.weekday - 1) % 7];
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            decoration: isToday
                                ? BoxDecoration(
                                    color: AppColors.accentPeach.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.accentPeach.withOpacity(0.7)),
                                  )
                                : null,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${dt.day}', style: TextStyle(fontWeight: FontWeight.w700, color: isToday ? AppColors.accentPeach : AppColors.textPrimary)),
                                Text(wd, style: TextStyle(fontSize: 10, color: isToday ? AppColors.accentPeach : AppColors.textSecondary)),
                              ],
                            ),
                          );
                        }),
                      ),
                  ],
                  rows: _habits.map((h) {
                    return DataRow(
                      cells: [
                        DataCell(
                          SizedBox(
                            width: 195,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(h.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                                      Text(h.category, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 16, color: AppColors.textSecondary),
                                  tooltip: 'Удалить привычку',
                                  onPressed: () => _deleteHabit(h.id!),
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (final dt in visibleDays)
                          DataCell(
                            Builder(builder: (_) {
                              final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                              final checked = _logs[key]?.contains(h.id) ?? false;
                              return InkWell(
                                onTap: () => _toggle(key, h.id!),
                                borderRadius: BorderRadius.circular(7),
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    gradient: checked
                                        ? const LinearGradient(colors: [AppColors.accentPeach, Color(0xFFE07A5F)])
                                        : null,
                                    color: checked ? null : AppColors.bgDeep.withOpacity(0.75),
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color: checked ? AppColors.accentPeach : AppColors.borderMuted.withOpacity(0.5),
                                    ),
                                  ),
                                  child: checked ? const Icon(Icons.check, size: 16, color: Color(0xFF161E2F)) : null,
                                ),
                              );
                            }),
                          ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );

    if (widget.embedded) return card;
    return ListView(padding: const EdgeInsets.all(20), children: [card]);
  }
}
