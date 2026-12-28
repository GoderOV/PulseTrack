import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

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
  String _category = 'Здоровье';
  List<Habit> _habits = [];
  Map<String, Set<int>> _logs = {};
  bool _loading = true;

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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final days = DateTime(widget.year, widget.month + 1, 0).day;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Управление привычками', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 260,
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
                const SizedBox(height: 18),
                if (_habits.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('Список привычек пуст. Добавьте первую выше.', style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 10,
                      headingRowColor: WidgetStateProperty.all(AppColors.bgElevated),
                      columns: [
                        const DataColumn(label: Text('Привычка')),
                        for (int d = 1; d <= days; d++) DataColumn(label: Text('$d')),
                      ],
                      rows: _habits.map((h) {
                        return DataRow(
                          cells: [
                            DataCell(
                              SizedBox(
                                width: 190,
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
                            for (int d = 1; d <= days; d++)
                              DataCell(
                                Builder(builder: (_) {
                                  final key = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
                                  final checked = _logs[key]?.contains(h.id) ?? false;
                                  return InkWell(
                                    onTap: () => _toggle(key, h.id!),
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: checked ? AppColors.accentBlue : AppColors.bgDeep,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: checked ? AppColors.accentBlue : AppColors.borderMuted.withOpacity(0.5)),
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
              ],
            ),
          ),
        ),
      ],
    );
  }
}
