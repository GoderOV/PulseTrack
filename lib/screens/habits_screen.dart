import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/info_button.dart';
import '../widgets/talmo_ui.dart';

class HabitsScreen extends StatefulWidget {
  final int year;
  final int month;

  const HabitsScreen({super.key, required this.year, required this.month});

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen> {
  final _db = DbHelper.instance;
  final _nameCtrl = TextEditingController();
  final _hScrollCtrl = ScrollController();

  String _category = 'Здоровье';
  List<String> _categories = ['Здоровье', 'Питание', 'Вода', 'Спорт', 'Режим', 'Рост'];
  String _viewType = 'cards'; // 'cards' | 'year' (GitHub 365 per habit!) | 'month'
  List<Habit> _habits = [];
  Map<String, Set<int>> _monthLogs = {};
  Map<int, Set<String>> _yearLogsByHabit = {};
  bool _loading = true;

  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
  static const _monthsShort = ['Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'];

  static const _presetSuggestions = [
    ('Выпить 2.5 л воды', 'Вода'),
    ('Тренировка / Зал', 'Спорт'),
    ('10 000 шагов', 'Здоровье'),
    ('Чистое питание', 'Питание'),
    ('Чтение 30 минут', 'Рост'),
    ('Лечь спать до 23:30', 'Режим'),
    ('Растяжка 10 мин', 'Спорт'),
    ('Практика навыка 45 мин', 'Рост'),
  ];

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

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hScrollCtrl.dispose();
    super.dispose();
  }

  String _keyOf(DateTime dt) => '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() => _loading = true);
    final habits = await _db.getHabits();
    final cats = await _db.getHabitCategories();
    final monthLogs = await _db.getHabitLogsForMonth(widget.year, widget.month);
    final yearLogs = await _db.getHabitLogsByHabitForYear(widget.year);
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _categories = cats;
      if (!cats.contains(_category) && cats.isNotEmpty) _category = cats.first;
      _monthLogs = monthLogs;
      _yearLogsByHabit = yearLogs;
      _loading = false;
    });
  }

  Future<void> _openAddCategoryDialog() async {
    final c = PlannerColors.of(context);
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Новая категория привычек', style: TextStyle(color: c.ink)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Название (напр. Учёба, Финансы)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Добавить')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      final cat = ctrl.text.trim();
      await _db.addHabitCategory(cat);
      _category = cat;
      await _load();
    }
  }

  Future<void> _addHabit({String? presetName, String? presetCat}) async {
    final text = (presetName ?? _nameCtrl.text).trim();
    if (text.isEmpty) return;
    await _db.addHabit(Habit(name: text, category: presetCat ?? _category));
    if (presetName == null) _nameCtrl.clear();
    await _load();
  }

  Future<void> _deleteHabit(Habit h) async {
    final c = PlannerColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Удалить привычку?', style: TextStyle(color: c.ink)),
        content: Text('«${h.name}» и вся её история отметок будут удалены.', style: TextStyle(color: c.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PlannerColors.coral, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _db.deleteHabit(h.id!);
      await _load();
    }
  }

  Future<void> _toggle(String dateKey, int habitId) async {
    final current = _yearLogsByHabit[habitId]?.contains(dateKey) ?? false;
    await _db.toggleHabitLog(dateKey, habitId, !current);
    setState(() {
      final ySet = _yearLogsByHabit.putIfAbsent(habitId, () => <String>{});
      final mSet = _monthLogs.putIfAbsent(dateKey, () => <int>{});
      if (current) {
        ySet.remove(dateKey);
        mSet.remove(habitId);
      } else {
        ySet.add(dateKey);
        mSet.add(habitId);
      }
    });
  }

  int _calcStreak(int habitId) {
    final set = _yearLogsByHabit[habitId] ?? <String>{};
    int streak = 0;
    DateTime cursor = DateTime.now();
    for (int i = 0; i < 366; i++) {
      final k = _keyOf(cursor);
      if (set.contains(k)) {
        streak++;
      } else if (i > 0) {
        break;
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> _openPresetsDialog() async {
    final c = PlannerColors.of(context);
    final existing = _habits.map((h) => h.name.toLowerCase()).toSet();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Готовые шаблоны привычек', style: TextStyle(color: c.ink)),
        content: SizedBox(
          width: 380,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presetSuggestions.map((p) {
              final already = existing.contains(p.$1.toLowerCase());
              return ActionChip(
                avatar: Icon(already ? Icons.check : Icons.add, size: 15, color: already ? c.good : c.ink),
                label: Text(p.$1),
                onPressed: already
                    ? null
                    : () async {
                        await _addHabit(presetName: p.$1, presetCat: p.$2);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
              );
            }).toList(),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final now = DateTime.now();
    final todayKey = _keyOf(now);
    final narrow = MediaQuery.of(context).size.width < 820;

    final base = (now.year == widget.year && now.month == widget.month) ? now : DateTime(widget.year, widget.month, 1);
    final monday = base.subtract(Duration(days: (base.weekday - 1) % 7));
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));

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
                  title: 'Привычки',
                  subtitle: 'Ежедневная дисциплина и отдельная годовая сетка 365 дней для каждой привычки',
                  infoButton: const InfoIconButton(
                    title: 'Трекер привычек + Сетка 365',
                    summary: 'Каждая привычка автоматически получает собственное годовое табло (как на GitHub) — зелёные квадратики отмечают дни выполнения.',
                    howToUse: [
                      '«Карточки» — удобный вид с прогресс-заливкой, серией (streak) и отметками на текущую неделю.',
                      '«Сетка 365» — наглядное годовое табло для каждой привычки. При добавлении новой привычки табло создаётся само!',
                      '«Месяц» — классическая матрица привычек на выбранный месяц.',
                    ],
                  ),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'cards', label: Text('Карточки')),
                      ButtonSegment(value: 'year', label: Text('Сетка 365')),
                      ButtonSegment(value: 'month', label: Text('Месяц')),
                    ],
                    selected: {_viewType},
                    onSelectionChanged: (s) => setState(() => _viewType = s.first),
                  ),
                ),

                // Add Habit Card
                Container(
                  decoration: c.card(radius: 22),
                  padding: const EdgeInsets.all(18),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: narrow ? double.infinity : 300,
                        child: TextField(
                          controller: _nameCtrl,
                          onSubmitted: (_) => _addHabit(),
                          decoration: const InputDecoration(hintText: 'Новая привычка (напр. Зарядка 15 мин)', isDense: true),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _categories.contains(_category) ? _category : _categories.first,
                            dropdownColor: c.raised,
                            style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w500),
                            items: _categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _category = v);
                            },
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Добавить свою категорию',
                        child: OutlinedButton.icon(
                          onPressed: _openAddCategoryDialog,
                          icon: const Icon(Icons.create_new_folder_outlined, size: 15),
                          label: const Text('+ Категория'),
                        ),
                      ),
                      FilledButton.icon(onPressed: _addHabit, icon: const Icon(Icons.add, size: 17), label: const Text('Добавить')),
                      OutlinedButton.icon(onPressed: _openPresetsDialog, icon: const Icon(Icons.auto_awesome_outlined, size: 16), label: const Text('Шаблоны')),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                if (_habits.isEmpty)
                  Container(
                    width: double.infinity,
                    decoration: c.card(),
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text('Список привычек пуст. Добавьте свою первую привычку или выберите из шаблонов.', style: TextStyle(color: c.muted)),
                    ),
                  )
                else if (_viewType == 'cards')
                  ..._habits.map((h) => _buildHabitCard(c, h, weekDays, todayKey))
                else if (_viewType == 'year')
                  ..._habits.map((h) => _buildHabitYearHeatmapCard(c, h, todayKey))
                else
                  _buildMonthMatrixCard(c, todayKey),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHabitCard(PlannerColors c, Habit h, List<DateTime> weekDays, String todayKey) {
    final ySet = _yearLogsByHabit[h.id!] ?? <String>{};
    final doneToday = ySet.contains(todayKey);
    int weekDone = 0;
    for (final dt in weekDays) {
      if (ySet.contains(_keyOf(dt))) weekDone++;
    }
    final pct = weekDone / 7.0;
    final streak = _calcStreak(h.id!);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: c.card(radius: 20, highlight: doneToday),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: pct.clamp(0.0, 1.0),
              child: Container(color: c.goodSoft),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              runSpacing: 10,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => _toggle(todayKey, h.id!),
                      borderRadius: BorderRadius.circular(99),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: doneToday ? c.good : c.raised,
                          shape: BoxShape.circle,
                          border: Border.all(color: doneToday ? c.good : c.borderStrong, width: 1.5),
                        ),
                        child: Icon(Icons.check, size: 17, color: doneToday ? Colors.white : c.muted),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(h.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                        const SizedBox(height: 2),
                        Text(
                          '${h.category} · $weekDone/7 за нед. · ${ySet.length} дн. за ${widget.year}${streak > 0 ? ' · серия $streak дн.' : ''}',
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...weekDays.map((dt) {
                      final k = _keyOf(dt);
                      final ok = ySet.contains(k);
                      final isToday = k == todayKey;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Tooltip(
                          message: '${dt.day} ${_monthsShort[dt.month - 1]} (${_weekdays[(dt.weekday - 1) % 7]})',
                          child: InkWell(
                            onTap: () => _toggle(k, h.id!),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: 30,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: ok ? c.good : c.raised,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isToday ? c.ink : (ok ? c.good : c.borderStrong),
                                  width: isToday ? 1.8 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(_weekdays[(dt.weekday - 1) % 7], style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: ok ? Colors.white.withOpacity(0.85) : c.muted)),
                                  Text('${dt.day}', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: ok ? Colors.white : c.ink)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: Icon(Icons.delete_outline, size: 18, color: c.muted),
                      tooltip: 'Удалить привычку',
                      onPressed: () => _deleteHabit(h),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Automatic GitHub-style 365-day GREEN visual grid for EACH habit!
  Widget _buildHabitYearHeatmapCard(PlannerColors c, Habit h, String todayKey) {
    final ySet = _yearLogsByHabit[h.id!] ?? <String>{};
    final doneToday = ySet.contains(todayKey);
    final streak = _calcStreak(h.id!);
    final yearStart = DateTime(widget.year, 1, 1);
    final yearEnd = DateTime(widget.year, 12, 31);
    final startOffset = (yearStart.weekday - 1) % 7;
    final gridStart = yearStart.subtract(Duration(days: startOffset));
    final totalDaysInYear = yearEnd.difference(yearStart).inDays + 1;
    final pct = ((ySet.length / totalDaysInYear) * 100).toStringAsFixed(1);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: c.card(radius: 22),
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: c.good, borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(h.name, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
                      Text('${h.category} · ${ySet.length} из $totalDaysInYear дн. ($pct%)${streak > 0 ? ' · серия $streak дн.' : ''}', style: TextStyle(fontSize: 12, color: c.muted)),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    style: doneToday ? FilledButton.styleFrom(backgroundColor: c.good, foregroundColor: Colors.white) : null,
                    onPressed: () => _toggle(todayKey, h.id!),
                    icon: Icon(doneToday ? Icons.check : Icons.add, size: 16),
                    label: Text(doneToday ? 'Сегодня выполнено' : 'Отметить сегодня'),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.delete_outline, size: 18, color: c.muted),
                    onPressed: () => _deleteHabit(h),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Month labels
                Row(
                  children: [
                    const SizedBox(width: 24),
                    for (int w = 0; w < 53; w++)
                      Builder(builder: (_) {
                        final d = gridStart.add(Duration(days: w * 7));
                        final prev = gridStart.add(Duration(days: (w - 1) * 7));
                        final show = d.year == widget.year && (w == 0 || d.month != prev.month);
                        return SizedBox(
                          width: 17,
                          height: 14,
                          child: show
                              ? OverflowBox(
                                  alignment: Alignment.centerLeft,
                                  maxWidth: 40,
                                  maxHeight: 14,
                                  child: Text(
                                    _monthsShort[d.month - 1],
                                    maxLines: 1,
                                    softWrap: false,
                                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: c.muted),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        );
                      }),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      child: Column(
                        children: ['П', 'В', 'С', 'Ч', 'П', 'С', 'В']
                            .map((wd) => SizedBox(
                                  height: 17,
                                  child: Align(alignment: Alignment.centerLeft, child: Text(wd, style: TextStyle(fontSize: 9, color: c.muted))),
                                ))
                            .toList(),
                      ),
                    ),
                    for (int w = 0; w < 53; w++)
                      Column(
                        children: [
                          for (int r = 0; r < 7; r++)
                            Builder(builder: (_) {
                              final day = gridStart.add(Duration(days: w * 7 + r));
                              if (day.isBefore(yearStart) || day.isAfter(yearEnd)) {
                                return const SizedBox(width: 17, height: 17);
                              }
                              final key = _keyOf(day);
                              final done = ySet.contains(key);
                              final isToday = key == todayKey;
                              return Padding(
                                padding: const EdgeInsets.all(1.5),
                                child: Tooltip(
                                  message: '${day.day} ${_monthsShort[day.month - 1]} (${_weekdays[r]}): ${done ? 'Выполнено' : 'Не отмечено'}',
                                  child: InkWell(
                                    onTap: () => _toggle(key, h.id!),
                                    borderRadius: BorderRadius.circular(3.5),
                                    child: Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: done ? const Color(0xFF22A055) : c.emptyTile,
                                        borderRadius: BorderRadius.circular(3.5),
                                        border: isToday ? Border.all(color: c.ink, width: 1.6) : null,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthMatrixCard(PlannerColors c, String todayKey) {
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final visibleDays = List.generate(daysInMonth, (i) => DateTime(widget.year, widget.month, i + 1));

    return Container(
      decoration: c.card(radius: 22),
      padding: const EdgeInsets.all(18),
      child: Scrollbar(
        controller: _hScrollCtrl,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _hScrollCtrl,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 10),
          child: DataTable(
            columnSpacing: 10,
            headingRowHeight: 52,
            headingRowColor: WidgetStateProperty.all(c.surfaceAlt),
            columns: [
              DataColumn(label: Text('Привычка', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700))),
              for (final dt in visibleDays)
                DataColumn(
                  label: Builder(builder: (_) {
                    final key = _keyOf(dt);
                    final isToday = key == todayKey;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      decoration: isToday
                          ? BoxDecoration(color: c.goodSoft, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.good))
                          : null,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('${dt.day}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isToday ? c.good : c.ink)),
                          Text(_weekdays[(dt.weekday - 1) % 7], style: TextStyle(fontSize: 9.5, color: isToday ? c.good : c.muted)),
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
                      width: 200,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(h.name, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, color: c.ink)),
                                Text(h.category, style: TextStyle(fontSize: 10.5, color: c.muted)),
                              ],
                            ),
                          ),
                          IconButton(icon: Icon(Icons.close, size: 15, color: c.muted), onPressed: () => _deleteHabit(h)),
                        ],
                      ),
                    ),
                  ),
                  for (final dt in visibleDays)
                    DataCell(
                      Builder(builder: (_) {
                        final key = _keyOf(dt);
                        final checked = _monthLogs[key]?.contains(h.id) ?? false;
                        return InkWell(
                          onTap: () => _toggle(key, h.id!),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: checked ? c.good : c.emptyTile,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: checked ? const Icon(Icons.check, size: 15, color: Colors.white) : null,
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
    );
  }
}
