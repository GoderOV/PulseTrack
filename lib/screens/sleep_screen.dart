import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';

class SleepScreen extends StatefulWidget {
  final int year;
  final bool embedded;
  const SleepScreen({super.key, required this.year, this.embedded = false});

  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> {
  final _db = DbHelper.instance;
  final _scrollCtrl = ScrollController();
  Map<String, SleepLevel> _sleepMap = {};
  String? _hoveredDateText;
  bool _loading = true;

  static const _monthsShort = ['Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'];
  static const _weekdaysShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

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

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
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
    final todayKey = _todayKey();

    final counts = {for (final l in SleepLevel.values) l: 0};
    for (final v in _sleepMap.values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }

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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Годовой трекер сна (365 дней)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      Text(
                        _hoveredDateText ?? 'Нажмите на квадратик с числом дня или кнопку «Отметить сегодня»',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  FilledButton.icon(
                    onPressed: () => _pickSleepLevel(todayKey),
                    icon: const Icon(Icons.bedtime_outlined, size: 17),
                    label: Text('Отметить сегодня ($todayKey)'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Current Week Sleep Strip (Somnia / Sleep Cycle style)
              Builder(builder: (_) {
                final now = DateTime.now();
                final monday = now.subtract(Duration(days: (now.weekday - 1) % 7));
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.bgDeep.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderMuted.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: List.generate(7, (i) {
                      final dt = monday.add(Duration(days: i));
                      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                      final lvl = _sleepMap[key];
                      final isToday = key == todayKey;
                      return InkWell(
                        onTap: () => _pickSleepLevel(key),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Column(
                            children: [
                              Text(_weekdaysShort[i], style: TextStyle(fontSize: 10.5, color: isToday ? AppColors.dynamicAccent : AppColors.textSecondary)),
                              const SizedBox(height: 5),
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: lvl?.color ?? AppColors.sleepEmpty,
                                  shape: BoxShape.circle,
                                  border: isToday ? Border.all(color: AppColors.dynamicAccent, width: 2) : null,
                                ),
                                child: Text(
                                  '${dt.day}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: lvl != null ? Colors.black.withOpacity(0.85) : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }),
              const SizedBox(height: 14),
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
              Scrollbar(
                controller: _scrollCtrl,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Month headers (single line, no wrapping)
                      Row(
                        children: [
                          const SizedBox(width: 30),
                          for (int w = 0; w < 53; w++)
                            Builder(builder: (_) {
                              final d = gridStart.add(Duration(days: w * 7));
                              final prev = gridStart.add(Duration(days: (w - 1) * 7));
                              final show = d.year == widget.year && (w == 0 || d.month != prev.month);
                              return SizedBox(
                                width: 22,
                                child: Text(
                                  show ? _monthsShort[d.month - 1] : '',
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.visible,
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                                ),
                              );
                            }),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 30,
                            child: Column(
                              children: _weekdaysShort
                                  .map((wd) => SizedBox(
                                        height: 22,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: Text(wd, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                        ),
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
                                    final inYear = !day.isBefore(yearStart) && !day.isAfter(yearEnd);
                                    if (!inYear) return const SizedBox(width: 22, height: 22);

                                    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
                                    final lvl = _sleepMap[key];
                                    final isToday = key == todayKey;
                                    final label = '${day.day} ${_monthsShort[day.month - 1]} (${_weekdaysShort[r]})';

                                    return Padding(
                                      padding: const EdgeInsets.all(1.5),
                                      child: MouseRegion(
                                        onEnter: (_) => setState(() => _hoveredDateText = '$label — ${lvl?.subtitle ?? 'не отмечено'}'),
                                        child: Tooltip(
                                          message: '$label: ${lvl?.subtitle ?? 'Нет данных'}',
                                          child: InkWell(
                                            onTap: () => _pickSleepLevel(key),
                                            borderRadius: BorderRadius.circular(4),
                                            child: Container(
                                              width: 19,
                                              height: 19,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: lvl?.color ?? AppColors.sleepEmpty.withOpacity(0.85),
                                                borderRadius: BorderRadius.circular(4),
                                                border: isToday
                                                    ? Border.all(color: AppColors.accentPeach, width: 1.8)
                                                    : Border.all(color: AppColors.borderMuted.withOpacity(0.25)),
                                              ),
                                              child: Text(
                                                '${day.day}',
                                                style: TextStyle(
                                                  fontSize: 8.5,
                                                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                                                  color: lvl != null
                                                      ? Colors.black.withOpacity(0.8)
                                                      : (isToday ? AppColors.accentPeach : AppColors.textSecondary.withOpacity(0.65)),
                                                ),
                                              ),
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
              ),
            ],
          ),
        ),
        if (!widget.embedded) ...[
          const SizedBox(height: 16),
          Container(
            decoration: AppColors.glassCard(),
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
        ],
      ],
    );

    if (widget.embedded) return content;
    return ListView(padding: const EdgeInsets.all(20), children: [content]);
  }
}
