import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';

class BodyMetricsScreen extends StatefulWidget {
  const BodyMetricsScreen({super.key});

  @override
  State<BodyMetricsScreen> createState() => _BodyMetricsScreenState();
}

class _BodyMetricsScreenState extends State<BodyMetricsScreen> {
  final _db = DbHelper.instance;
  final _valueCtrl = TextEditingController();
  final _customNameCtrl = TextEditingController();
  final _customUnitCtrl = TextEditingController(text: 'см');

  static const _presetMetrics = <String, String>{
    'Вес': 'кг',
    'Рост': 'см',
    'Обхват груди': 'см',
    'Обхват талии': 'см',
    'Обхват бёдер': 'см',
    'Бицепс': 'см',
    'Бедро': 'см',
    'Процент жира': '%',
    'Своя метрика...': '',
  };

  String _selectedMetric = 'Вес';
  String _chartMetric = 'Вес';
  DateTime _selectedDate = DateTime.now();
  List<BodyMetricEntry> _allEntries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await _db.getBodyMetrics();
    if (!mounted) return;
    setState(() {
      _allEntries = list;
      _loading = false;
    });
  }

  Future<void> _addMetric() async {
    final name = _selectedMetric == 'Своя метрика...' ? _customNameCtrl.text.trim() : _selectedMetric;
    final unit = _selectedMetric == 'Своя метрика...'
        ? (_customUnitCtrl.text.trim().isEmpty ? 'ед.' : _customUnitCtrl.text.trim())
        : (_presetMetrics[_selectedMetric] ?? '');
    final val = double.tryParse(_valueCtrl.text.trim().replaceAll(',', '.'));
    if (name.isEmpty || val == null || val <= 0) return;

    final dateKey = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    await _db.addBodyMetric(BodyMetricEntry(date: dateKey, metricName: name, value: val, unit: unit));
    _valueCtrl.clear();
    _customNameCtrl.clear();
    _chartMetric = name;
    await _load();
  }

  double? _latestValue(String name) {
    for (final e in _allEntries) {
      if (e.metricName == name) return e.value;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final weight = _latestValue('Вес');
    final height = _latestValue('Рост');
    double? bmi;
    if (weight != null && height != null && height > 0) {
      final hM = height / 100.0;
      bmi = weight / (hM * hM);
    }

    final availableMetricNames = {..._presetMetrics.keys.where((k) => k != 'Своя метрика...'), ..._allEntries.map((e) => e.metricName)}.toList();

    final chartPoints = _allEntries.where((e) => e.metricName == _chartMetric).toList().reversed.map((e) => ChartBarItem(e.date.substring(5), e.value)).toList();

    final latestMap = <String, BodyMetricEntry>{};
    for (final e in _allEntries) {
      latestMap.putIfAbsent(e.metricName, () => e);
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Параметры тела и замеры', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    if (bmi != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: AppColors.accentBlue.withOpacity(0.16), borderRadius: BorderRadius.circular(99)),
                        child: Text('ИМТ: ${bmi.toStringAsFixed(1)}', style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text('${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setState(() => _selectedDate = picked);
                      },
                    ),
                    DropdownButton<String>(
                      value: _selectedMetric,
                      dropdownColor: AppColors.bgElevated,
                      items: _presetMetrics.keys.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedMetric = v);
                      },
                    ),
                    if (_selectedMetric == 'Своя метрика...') ...[
                      SizedBox(width: 160, child: TextField(controller: _customNameCtrl, decoration: const InputDecoration(labelText: 'Название замера'))),
                      SizedBox(width: 80, child: TextField(controller: _customUnitCtrl, decoration: const InputDecoration(labelText: 'Ед.'))),
                    ],
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: _valueCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: 'Значение (${_presetMetrics[_selectedMetric] ?? ''})'),
                      ),
                    ),
                    FilledButton.icon(onPressed: _addMetric, icon: const Icon(Icons.add), label: const Text('Сохранить')),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (latestMap.isNotEmpty) ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: latestMap.values.map((m) {
              return Container(
                width: 165,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderMuted.withOpacity(0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.metricName, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    const SizedBox(height: 6),
                    Text('${m.value} ${m.unit}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    Text(m.date, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Динамика параметра', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    DropdownButton<String>(
                      value: availableMetricNames.contains(_chartMetric) ? _chartMetric : availableMetricNames.first,
                      dropdownColor: AppColors.bgElevated,
                      items: availableMetricNames.map((n) => DropdownMenuItem(value: n, child: Text(n))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _chartMetric = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SimpleLineChart(points: chartPoints),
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
                const Text('История замеров', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                if (_allEntries.isEmpty)
                  const Text('Замеров пока нет.', style: TextStyle(color: AppColors.textSecondary))
                else
                  ..._allEntries.take(25).map((e) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${e.metricName}: ${e.value} ${e.unit}'),
                        subtitle: Text(e.date, style: const TextStyle(color: AppColors.textSecondary)),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 17, color: AppColors.textSecondary),
                          onPressed: () async {
                            await _db.deleteBodyMetric(e.id!);
                            await _load();
                          },
                        ),
                      )),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
