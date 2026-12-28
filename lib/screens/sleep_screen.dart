import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';

class SleepScreen extends StatefulWidget {
  final int year;
  const SleepScreen({super.key, required this.year});

  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> {
  final _db = DbHelper.instance;
  Map<String, SleepLevel> _sleepMap = {};
  bool _loading = true;

  static const _monthsShort = ['Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SleepScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await _db.getSleepForYear(widget.year);
    if (!mounted) return;
    setState(() {
      _sleepMap = data;
      _loading = false;
    });
  }

  Future<void> _pickSleepLevel(String dateKey) async {
    final chosen = await showDialog<({bool clear, SleepLevel? level})>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        title: Text('Сон за $dateKey'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: SleepLevel.values
              .map(
                (lvl) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: AppColors.borderMuted.withOpacity(0.45)),
                    ),
                    tileColor: AppColors.bgDeep,
                    leading: Container(width: 22, height: 22, decoration: BoxDecoration(color: lvl.color, borderRadius: BorderRadius.circular(6))),
                    title: Text(lvl.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(lvl.subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    onTap: () => Navigator.pop(ctx, (clear: false, level: lvl)),
                  ),
                ),
              )
              .toList(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, (clear: true, level: null)), child: const Text('Очистить день')),
          TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('Отмена')),
        ],
      ),
    );

    if (chosen == null) return;
    await _db.setSleepDay(dateKey, chosen.clear ? null : chosen.level);
    setState(() {
      if (chosen.clear || chosen.level == null) {
        _sleepMap.remove(dateKey);
      } else {
        _sleepMap[dateKey] = chosen.level!;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final yearStart = DateTime(widget.year, 1, 1);
    final yearEnd = DateTime(widget.year, 12, 31);
    final startOffset = (yearStart.weekday - 1) % 7;
    final gridStart = yearStart.subtract(Duration(days: startOffset));

    final counts = {for (final l in SleepLevel.values) l: 0};
    for (final v in _sleepMap.values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Годовой трекер сна (365 дней)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const Text('Нажмите на квадратик дня, чтобы выбрать цвет и продолжительность сна',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  children: SleepLevel.values
                      .map((l) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(width: 13, height: 13, decoration: BoxDecoration(color: l.color, borderRadius: BorderRadius.circular(3))),
                              const SizedBox(width: 6),
                              Text('${l.subtitle} (${counts[l]})', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            ],
                          ))
                      .toList(),
                ),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const SizedBox(width: 28),
                          for (int w = 0; w < 53; w++)
                            Builder(builder: (_) {
                              final d = gridStart.add(Duration(days: w * 7));
                              final prev = gridStart.add(Duration(days: (w - 1) * 7));
                              final show = d.year == widget.year && (w == 0 || d.month != prev.month);
                              return SizedBox(
                                width: 17,
                                child: Text(show ? _monthsShort[d.month - 1] : '',
                                    style: const TextStyle(fontSize: 10, color: AppColors.textSecondary), overflow: TextOverflow.visible),
                              );
                            }),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(
                            width: 28,
                            child: Column(
                              children: [
                                SizedBox(height: 17, child: Text('Пн', style: TextStyle(fontSize: 10, color: AppColors.textSecondary))),
                                SizedBox(height: 17),
                                SizedBox(height: 17, child: Text('Ср', style: TextStyle(fontSize: 10, color: AppColors.textSecondary))),
                                SizedBox(height: 17),
                                SizedBox(height: 17, child: Text('Пт', style: TextStyle(fontSize: 10, color: AppColors.textSecondary))),
                                SizedBox(height: 17),
                                SizedBox(height: 17),
                              ],
                            ),
                          ),
                          for (int w = 0; w < 53; w++)
                            Column(
                              children: [
                                for (int r = 0; r < 7; r++)
                                  Builder(builder: (_) {
                                    final day = gridStart.add(Duration(days: w * 7 + r));
                                    final inYear = !day.isBefore(yearStart) && !day.isAfter(yearEnd);
                                    if (!inYear) return const SizedBox(width: 17, height: 17);
                                    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
                                    final lvl = _sleepMap[key];
                                    return Padding(
                                      padding: const EdgeInsets.all(1.5),
                                      child: Tooltip(
                                        message: '$key: ${lvl?.subtitle ?? 'Нет данных'}',
                                        child: InkWell(
                                          onTap: () => _pickSleepLevel(key),
                                          borderRadius: BorderRadius.circular(3),
                                          child: Container(
                                            width: 14,
                                            height: 14,
                                            decoration: BoxDecoration(color: lvl?.color ?? AppColors.sleepEmpty, borderRadius: BorderRadius.circular(3)),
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
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Распределение сна за год', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SimpleBarChart(
                  suffix: ' дн.',
                  items: SleepLevel.values.map((l) => ChartBarItem(l.title, (counts[l] ?? 0).toDouble(), color: l.color)).toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
