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
  String _viewType = 'cards'; // 'cards' (@dayrise.app style) | 'week' | 'month'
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

  List<DateTime> _buildWeekDays() {
    final now = DateTime.now();
    final base = (now.year == widget.year && now.month == widget.month) ? now : DateTime(widget.year, widget.month, 1);
    final monday = base.subtract(Duration(days: (base.weekday - 1) % 7)).add(Duration(days: _selectedWeekOffset * 7));
    return List.generate(7, (i) => monday.add(Duration(days: i)));
  }

  List<DateTime> _buildVisibleDays() {
    if (_viewType == 'month') {
      final days = DateTime(widget.year, widget.month + 1, 0).day;
      return List.generate(days, (i) => DateTime(widget.year, widget.month, i + 1));
    }
    return _buildWeekDays();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final visibleDays = _buildVisibleDays();
    final weekDays = _buildWeekDays();
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final accent = AppColors.dynamicAccent;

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
              const Text('Привычки', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'cards', label: Text('Карточки')),
                  ButtonSegment(value: 'week', label: Text('Неделя')),
                  ButtonSegment(value: 'month', label: Text('Месяц')),
                ],
                selected: {_viewType},
                onSelectionChanged: (s) => setState(() => _viewType = s.first),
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
          else if (_viewType == 'cards')
            // Progress-filled Habit Cards (@dayrise.app / @pomodorohero style)
            Column(
              children: _habits.map((h) {
                final doneToday = _logs[todayKey]?.contains(h.id) ?? false;
                int weekDone = 0;
                for (final dt in weekDays) {
                  final k = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                  if (_logs[k]?.contains(h.id) ?? false) weekDone++;
                }
                final pct = weekDone / 7.0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.bgDeep.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: doneToday ? accent.withOpacity(0.7) : AppColors.borderMuted.withOpacity(0.35),
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Soft progress background fill
                      Positioned.fill(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: pct.clamp(0.0, 1.0),
                          child: Container(color: accent.withOpacity(0.14)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () => _toggle(todayKey, h.id!),
                                  borderRadius: BorderRadius.circular(99),
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: doneToday ? accent : Colors.transparent,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: doneToday ? accent : AppColors.borderMuted),
                                    ),
                                    child: Icon(
                                      Icons.check,
                                      size: 17,
                                      color: doneToday ? const Color(0xFF161E2F) : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(h.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                    Text('${h.category} • $weekDone/7 на этой неделе',
                                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ...weekDays.map((dt) {
                                  final k = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                                  final ok = _logs[k]?.contains(h.id) ?? false;
                                  final isToday = k == todayKey;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                                    child: Tooltip(
                                      message: '${dt.day} ${_weekdays[(dt.weekday - 1) % 7]}',
                                      child: InkWell(
                                        onTap: () => _toggle(k, h.id!),
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          width: 22,
                                          height: 22,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: ok ? accent : AppColors.bgSurface.withOpacity(0.8),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(
                                              color: isToday ? AppColors.textPrimary : AppColors.borderMuted.withOpacity(0.35),
                                            ),
                                          ),
                                          child: Text(
                                            _weekdays[(dt.weekday - 1) % 7][0],
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: ok ? const Color(0xFF161E2F) : AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                const SizedBox(width: 6),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 16, color: AppColors.textSecondary),
                                  tooltip: 'Удалить привычку',
                                  onPressed: () => _deleteHabit(h.id!),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            )
          else
            // Week or Month Matrix Table
            Scrollbar(
              controller: _hScrollCtrl,
              thumbVisibility: _viewType == 'month',
              child: SingleChildScrollView(
                controller: _hScrollCtrl,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 10),
                child: DataTable(
                  columnSpacing: _viewType == 'week' ? 18 : 10,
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
                                    color: accent.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: accent.withOpacity(0.7)),
                                  )
                                : null,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${dt.day}', style: TextStyle(fontWeight: FontWeight.w700, color: isToday ? accent : AppColors.textPrimary)),
                                Text(wd, style: TextStyle(fontSize: 10, color: isToday ? accent : AppColors.textSecondary)),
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
                                    color: checked ? accent : AppColors.bgDeep.withOpacity(0.75),
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color: checked ? accent : AppColors.borderMuted.withOpacity(0.5),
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
