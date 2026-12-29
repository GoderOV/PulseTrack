import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/info_button.dart';
import '../widgets/talmo_ui.dart';

class SleepScreen extends StatefulWidget {
  final int year;
  const SleepScreen({super.key, required this.year});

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

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _keyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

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
    final c = PlannerColors.of(context);
    final chosen = await showDialog<({bool clear, SleepLevel? level})>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Сон за $dateKey', style: TextStyle(color: c.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: SleepLevel.values
              .map(
                (lvl) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: c.borderStrong),
                    ),
                    tileColor: c.raised,
                    leading: Container(width: 22, height: 22, decoration: BoxDecoration(color: lvl.color, borderRadius: BorderRadius.circular(6))),
                    title: Text(lvl.title, style: TextStyle(fontWeight: FontWeight.w600, color: c.ink)),
                    subtitle: Text(lvl.subtitle, style: TextStyle(fontSize: 12, color: c.muted)),
                    onTap: () => Navigator.pop(ctx, (clear: false, level: lvl)),
                  ),
                ),
              )
              .toList(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, (clear: true, level: null)), child: const Text('Очистить')),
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
    final c = PlannerColors.of(context);
    final narrow = MediaQuery.of(context).size.width < 820;

    final yearStart = DateTime(widget.year, 1, 1);
    final yearEnd = DateTime(widget.year, 12, 31);
    final startOffset = (yearStart.weekday - 1) % 7;
    final gridStart = yearStart.subtract(Duration(days: startOffset));
    final todayKey = _keyOf(DateTime.now());

    final counts = {for (final l in SleepLevel.values) l: 0};
    for (final v in _sleepMap.values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    final avgHours = _sleepMap.isEmpty
        ? 0.0
        : _sleepMap.values.fold<double>(0, (s, e) => s + e.estimatedHours) / _sleepMap.length;
    final greenPct = _sleepMap.isEmpty ? 0 : (((counts[SleepLevel.green] ?? 0) + (counts[SleepLevel.lime] ?? 0)) / _sleepMap.length * 100).round();

    final now = DateTime.now();
    final monday = now.subtract(Duration(days: (now.weekday - 1) % 7));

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
                  title: 'Сон 365',
                  subtitle: _hoveredDateText ?? 'Годовая карта сна за ${widget.year} год · нажмите на любой день, чтобы выбрать цвет',
                  infoButton: const InfoIconButton(
                    title: 'Годовой трекер сна (365 дней)',
                    summary: 'Цветовая карта качества сна на весь год по вашей шкале: от красного (< 6 ч) до насыщенно-зелёного (8+ ч).',
                    howToUse: [
                      'Нажмите на кружок в ленте текущей недели или на любой квадратик с числом в сетке.',
                      'Выберите длительность сна — квадратик сразу окрасится, а аналитика ниже пересчитается.',
                      'Прокрутите сетку вправо/влево на узком экране, чтобы посмотреть все месяцы года.',
                    ],
                  ),
                  trailing: FilledButton.icon(
                    onPressed: () => _pickSleepLevel(todayKey),
                    icon: const Icon(Icons.bedtime_outlined, size: 17),
                    label: Text('Отметить сегодня ($todayKey)'),
                  ),
                ),

                // Compact KPI Strip
                Row(
                  children: [
                    Expanded(child: TalmoKpiCard(inverted: true, icon: Icons.nights_stay_outlined, label: 'Отмечено ночей', value: '${_sleepMap.length}', delta: '${widget.year} год', deltaPositive: _sleepMap.isNotEmpty)),
                    const SizedBox(width: 12),
                    Expanded(child: TalmoKpiCard(icon: Icons.schedule, label: 'Средний сон', value: _sleepMap.isEmpty ? '—' : '${avgHours.toStringAsFixed(1)} ч', delta: avgHours >= 7.5 ? 'Хороший режим' : 'Цель 7.5–8+ ч', deltaPositive: avgHours >= 7.0)),
                    const SizedBox(width: 12),
                    Expanded(child: TalmoKpiCard(icon: Icons.check_circle_outline, label: 'Норма (7+ ч)', value: '$greenPct%', delta: 'салат. + зелён.', deltaPositive: greenPct >= 60)),
                  ],
                ),
                const SizedBox(height: 16),

                // Week strip + 365 grid card
                Container(
                  decoration: c.card(radius: 24),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: List.generate(7, (i) {
                            final dt = monday.add(Duration(days: i));
                            final key = _keyOf(dt);
                            final lvl = _sleepMap[key];
                            final isToday = key == todayKey;
                            return InkWell(
                              onTap: () => _pickSleepLevel(key),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Column(
                                  children: [
                                    Text(_weekdaysShort[i], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isToday ? c.ink : c.muted)),
                                    const SizedBox(height: 5),
                                    Container(
                                      width: 32,
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: lvl?.color ?? c.emptyTile,
                                        shape: BoxShape.circle,
                                        border: isToday ? Border.all(color: c.ink, width: 2.2) : null,
                                      ),
                                      child: Text(
                                        '${dt.day}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: lvl != null ? Colors.black.withOpacity(0.86) : c.ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 14,
                        runSpacing: 8,
                        children: SleepLevel.values
                            .map((l) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(width: 13, height: 13, decoration: BoxDecoration(color: l.color, borderRadius: BorderRadius.circular(4))),
                                    const SizedBox(width: 6),
                                    Text('${l.subtitle} (${counts[l]})', style: TextStyle(fontSize: 12.2, color: c.muted, fontWeight: FontWeight.w500)),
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
                              // Properly spaced month labels (never clipped!)
                              Row(
                                children: [
                                  const SizedBox(width: 32),
                                  for (int w = 0; w < 53; w++)
                                    Builder(builder: (_) {
                                      final d = gridStart.add(Duration(days: w * 7));
                                      final prev = gridStart.add(Duration(days: (w - 1) * 7));
                                      final show = d.year == widget.year && (w == 0 || d.month != prev.month);
                                      return SizedBox(
                                        width: 24,
                                        height: 16,
                                        child: show
                                            ? OverflowBox(
                                                alignment: Alignment.centerLeft,
                                                maxWidth: 44,
                                                maxHeight: 16,
                                                child: Text(
                                                  _monthsShort[d.month - 1],
                                                  maxLines: 1,
                                                  softWrap: false,
                                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.muted),
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      );
                                    }),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 32,
                                    child: Column(
                                      children: _weekdaysShort
                                          .map((wd) => SizedBox(
                                                height: 24,
                                                child: Align(
                                                  alignment: Alignment.centerLeft,
                                                  child: Text(wd, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.muted)),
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
                                            if (day.isBefore(yearStart) || day.isAfter(yearEnd)) {
                                              return const SizedBox(width: 24, height: 24);
                                            }
                                            final key = _keyOf(day);
                                            final lvl = _sleepMap[key];
                                            final isToday = key == todayKey;
                                            final label = '${day.day} ${_monthsShort[day.month - 1]} (${_weekdaysShort[r]})';

                                            return Padding(
                                              padding: const EdgeInsets.all(2),
                                              child: MouseRegion(
                                                onEnter: (_) => setState(() => _hoveredDateText = '$label — ${lvl?.subtitle ?? 'не отмечено'}'),
                                                child: Tooltip(
                                                  message: '$label: ${lvl?.subtitle ?? 'Нет данных'}',
                                                  child: InkWell(
                                                    onTap: () => _pickSleepLevel(key),
                                                    borderRadius: BorderRadius.circular(5),
                                                    child: Container(
                                                      width: 20,
                                                      height: 20,
                                                      alignment: Alignment.center,
                                                      decoration: BoxDecoration(
                                                        color: lvl?.color ?? c.emptyTile,
                                                        borderRadius: BorderRadius.circular(5),
                                                        border: isToday ? Border.all(color: c.ink, width: 2) : null,
                                                      ),
                                                      child: Text(
                                                        '${day.day}',
                                                        style: TextStyle(
                                                          fontSize: 8.8,
                                                          fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                                                          color: lvl != null ? Colors.black.withOpacity(0.84) : c.muted,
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
                const SizedBox(height: 16),

                Container(
                  decoration: c.card(radius: 24),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Распределение сна за ${widget.year} год', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
                      const SizedBox(height: 12),
                      SimpleBarChart(
                        suffix: ' дн.',
                        items: SleepLevel.values.map((l) => ChartBarItem(l.title, (counts[l] ?? 0).toDouble(), color: l.color)).toList(),
                      ),
                    ],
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
