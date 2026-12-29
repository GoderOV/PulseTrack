import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../services/health_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/info_button.dart';
import '../widgets/talmo_ui.dart';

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
  UserProfileSettings _profile = const UserProfileSettings();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _valueCtrl.dispose();
    _customNameCtrl.dispose();
    _customUnitCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await _db.getBodyMetrics();
    final prof = await UserProfileSettings.load();
    if (!mounted) return;
    setState(() {
      _allEntries = list;
      _profile = prof;
      _loading = false;
    });
  }

  Future<void> _pickBirthDate() async {
    final initial = (_profile.birthDateIso != null ? DateTime.tryParse(_profile.birthDateIso!) : null) ?? DateTime(2005, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1925),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 12)),
    );
    if (picked != null) {
      final iso = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      await _saveProfile(_profile.copyWith(birthDateIso: iso));
    }
  }

  Future<void> _saveProfile(UserProfileSettings next) async {
    await next.save();
    setState(() => _profile = next);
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
    final c = PlannerColors.of(context);
    final narrow = MediaQuery.of(context).size.width < 920;

    final weight = _latestValue('Вес');
    final height = _latestValue('Рост');
    final waist = _latestValue('Обхват талии');
    final hips = _latestValue('Обхват бёдер');
    final chest = _latestValue('Обхват груди');

    final calc = (weight != null && height != null && height > 0)
        ? HealthCalculator.calculate(
            weightKg: weight,
            heightCm: height,
            profile: _profile,
            waistCm: waist,
            hipsCm: hips,
            chestCm: chest,
          )
        : null;

    final availableMetricNames = {..._presetMetrics.keys.where((k) => k != 'Своя метрика...'), ..._allEntries.map((e) => e.metricName)}.toList();
    final chartPoints = _allEntries.where((e) => e.metricName == _chartMetric).toList().reversed.map((e) => ChartBarItem(e.date.substring(5), e.value)).toList();

    final latestMap = <String, BodyMetricEntry>{};
    for (final e in _allEntries) {
      latestMap.putIfAbsent(e.metricName, () => e);
    }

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
                  title: 'Параметры тела',
                  subtitle: 'Замеры, ИМТ, пропорции и научно-обоснованный расчёт КБЖУ под вашу цель',
                  infoButton: const InfoIconButton(
                    title: 'Параметры тела и калькулятор КБЖУ',
                    summary: 'Введите вес и рост, чтобы автоматически получить расчёт ИМТ, базового обмена (BMR), суточного расхода (TDEE) и целевых БЖУ.',
                    howToUse: [
                      'Добавьте как минимум «Вес» (кг) и «Рост» (см) в форме ниже.',
                      'Выберите вашу цель: Набор массы (+12%), Поддержание или Сушка (−18%).',
                      'Целевые КБЖУ автоматически синхронизируются с разделом «Питание».',
                    ],
                    note: 'Используемые формулы: Mifflin–St Jeor (1990, AJCN), классификация ИМТ ВОЗ и рекомендации белка ISSN Position Stand (Jäger et al., 2017). Это справочные рекомендации, а не медицинское заключение врача.',
                  ),
                ),

                // Mandatory clear non-medical disclaimer banner
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.warn.withOpacity(0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 19, color: c.warn),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Важно: все расчёты ИМТ, калорий и КБЖУ носят исключительно рекомендательный и информационный характер и не являются медицинским диагнозом или заключением врача.',
                          style: TextStyle(fontSize: 12.2, color: c.ink2, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),

                // Add metric card
                Container(
                  decoration: c.card(radius: 24),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Добавить новый замер', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 15),
                            label: Text('${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}'),
                            onPressed: () async {
                              final picked = await showDatePicker(context: context, initialDate: _selectedDate, firstDate: DateTime(2020), lastDate: DateTime(2035));
                              if (picked != null) setState(() => _selectedDate = picked);
                            },
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedMetric,
                                dropdownColor: c.raised,
                                style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w600),
                                items: _presetMetrics.keys.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _selectedMetric = v);
                                },
                              ),
                            ),
                          ),
                          if (_selectedMetric == 'Своя метрика...') ...[
                            SizedBox(width: 160, child: TextField(controller: _customNameCtrl, decoration: const InputDecoration(labelText: 'Название', isDense: true))),
                            SizedBox(width: 80, child: TextField(controller: _customUnitCtrl, decoration: const InputDecoration(labelText: 'Ед.', isDense: true))),
                          ],
                          SizedBox(
                            width: 130,
                            child: TextField(
                              controller: _valueCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onSubmitted: (_) => _addMetric(),
                              decoration: InputDecoration(labelText: 'Значение (${_presetMetrics[_selectedMetric] ?? ''})', isDense: true),
                            ),
                          ),
                          FilledButton.icon(onPressed: _addMetric, icon: const Icon(Icons.add, size: 17), label: const Text('Сохранить')),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Smart Goal & KBZhU Calculator Card (Dark .card--ink highlight)
                _buildCalculatorSection(c, narrow, calc),
                const SizedBox(height: 16),

                if (latestMap.isNotEmpty) ...[
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: latestMap.values.map((m) => Container(
                          width: 172,
                          padding: const EdgeInsets.all(16),
                          decoration: c.card(radius: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.metricName, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              Text('${m.value} ${m.unit}', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: c.ink)),
                              const SizedBox(height: 2),
                              Text(m.date, style: TextStyle(color: c.muted, fontSize: 11)),
                            ],
                          ),
                        )).toList(),
                  ),
                  const SizedBox(height: 16),
                ],

                Container(
                  decoration: c.card(radius: 24),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Динамика параметра', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: availableMetricNames.contains(_chartMetric) ? _chartMetric : availableMetricNames.first,
                                dropdownColor: c.raised,
                                style: TextStyle(color: c.ink, fontSize: 12.5),
                                items: availableMetricNames.map((n) => DropdownMenuItem(value: n, child: Text(n))).toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _chartMetric = v);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SimpleLineChart(points: chartPoints),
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
                      Text('История замеров', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.ink)),
                      const SizedBox(height: 10),
                      if (_allEntries.isEmpty)
                        Text('Замеров пока нет.', style: TextStyle(color: c.muted))
                      else
                        ..._allEntries.take(25).map((e) => Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
                              child: Row(
                                children: [
                                  Expanded(child: Text('${e.metricName}: ${e.value} ${e.unit}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.ink))),
                                  Text(e.date, style: TextStyle(fontSize: 12, color: c.muted)),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: Icon(Icons.close, size: 16, color: c.muted),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    onPressed: () async {
                                      await _db.deleteBodyMetric(e.id!);
                                      await _load();
                                    },
                                  ),
                                ],
                              ),
                            )),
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

  Widget _buildCalculatorSection(PlannerColors c, bool narrow, HealthCalculation? calc) {
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Профиль для расчёта КБЖУ', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: FitnessGoalMode.values.map((m) {
            final sel = _profile.goal == m;
            return ChoiceChip(
              label: Text(m.label),
              selected: sel,
              onSelected: (_) => _saveProfile(UserProfileSettings(
                sex: _profile.sex,
                age: _profile.age,
                activity: _profile.activity,
                goal: m,
                waterGoalMl: _profile.waterGoalMl,
                sleepGoalHours: _profile.sleepGoalHours,
              )),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'male', label: Text('Муж.')),
                ButtonSegment(value: 'female', label: Text('Жен.')),
              ],
              selected: {_profile.sex},
              onSelectionChanged: (s) => _saveProfile(UserProfileSettings(
                sex: s.first,
                age: _profile.age,
                activity: _profile.activity,
                goal: _profile.goal,
                waterGoalMl: _profile.waterGoalMl,
                sleepGoalHours: _profile.sleepGoalHours,
              )),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.cake_outlined, size: 16),
              label: Text(
                _profile.birthDateIso != null
                    ? 'ДР: ${_profile.birthDateIso} (${_profile.exactAge} л.)'
                    : 'Указать дату рождения (${_profile.exactAge} л.)',
              ),
              onPressed: _pickBirthDate,
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<ActivityLevel>(
                  value: _profile.activity,
                  dropdownColor: c.raised,
                  style: TextStyle(color: c.ink, fontSize: 12.8, fontWeight: FontWeight.w600),
                  items: ActivityLevel.values.map((a) => DropdownMenuItem(value: a, child: Text('${a.label} (${a.subtitle})'))).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      _saveProfile(UserProfileSettings(
                        sex: _profile.sex,
                        age: _profile.age,
                        activity: v,
                        goal: _profile.goal,
                        waterGoalMl: _profile.waterGoalMl,
                        sleepGoalHours: _profile.sleepGoalHours,
                      ));
                    }
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Источники формул: Mifflin–St Jeor (1990, AJCN) · ВОЗ (ИМТ) · ISSN Position Stand (2017, белок 1.6–2.0 г/кг).',
          style: TextStyle(fontSize: 11.2, color: c.muted),
        ),
      ],
    );

    final resultCard = Container(
      decoration: c.card(inverted: true, radius: 24),
      padding: const EdgeInsets.all(20),
      child: calc == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('РАСЧЁТ ИМТ И КБЖУ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: c.inkCardMuted)),
                const SizedBox(height: 10),
                Text('Добавьте замеры «Вес» (кг) и «Рост» (см) выше, чтобы увидеть персональные рекомендации.', style: TextStyle(color: c.inkCardText, fontSize: 13.5, height: 1.4)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('РЕКОМЕНДАЦИЯ · ${_profile.goal.label.toUpperCase()}', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.inkCardMuted)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0x286AD092), borderRadius: BorderRadius.circular(99)),
                      child: Text('ИМТ ${calc.bmi.toStringAsFixed(1)}', style: const TextStyle(color: Color(0xFF6AD092), fontWeight: FontWeight.w700, fontSize: 11.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('${calc.targetCalories} ккал / день', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: c.inkCardText, letterSpacing: -0.6)),
                Text('${calc.bmiCategory} · BMR ${calc.bmr.round()} · TDEE ${calc.tdee.round()} ккал', style: TextStyle(fontSize: 12, color: c.inkCardMuted)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _macroPill('Белки', '${calc.proteinGrams} г (${calc.proteinPerKg}/кг)', const Color(0xFF5FA2E3)),
                    _macroPill('Жиры', '${calc.fatGrams} г (${calc.fatPerKg}/кг)', const Color(0xFFE5B85B)),
                    _macroPill('Углеводы', '${calc.carbsGrams} г', const Color(0xFF6AD092)),
                    _macroPill('Вода', '~${calc.waterRecommendedMl} мл', const Color(0xFF81C7E8)),
                  ],
                ),
                if (calc.waistToHeight != null || calc.waistToHip != null || calc.chestToWaist != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      if (calc.waistToHeight != null) Text('Талия/Рост: ${calc.waistToHeight!.toStringAsFixed(2)} (норма < 0.50)', style: TextStyle(fontSize: 11.5, color: c.inkCardMuted)),
                      if (calc.waistToHip != null) Text('Талия/Бёдра: ${calc.waistToHip!.toStringAsFixed(2)}', style: TextStyle(fontSize: 11.5, color: c.inkCardMuted)),
                      if (calc.chestToWaist != null) Text('Грудь/Талия: ${calc.chestToWaist!.toStringAsFixed(2)}', style: TextStyle(fontSize: 11.5, color: c.inkCardMuted)),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(calc.smartAdvice, style: TextStyle(fontSize: 12.2, color: c.inkCardText.withOpacity(0.88), height: 1.42)),
              ],
            ),
    );

    return narrow
        ? Column(children: [
            Container(decoration: c.card(radius: 24), padding: const EdgeInsets.all(20), child: controls),
            const SizedBox(height: 14),
            resultCard,
          ])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 52, child: Container(decoration: c.card(radius: 24), padding: const EdgeInsets.all(20), child: controls)),
            const SizedBox(width: 16),
            Expanded(flex: 48, child: resultCard),
          ]);
  }

  Widget _macroPill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(color: color.withOpacity(0.18), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.45))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w700)),
          Text(value, style: const TextStyle(fontSize: 12.5, color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
