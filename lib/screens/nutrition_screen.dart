import 'package:flutter/material.dart';
import '../data/db_helper.dart';
import '../models/models.dart';
import '../services/health_calculator.dart';
import '../services/nutrition_service.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/info_button.dart';
import '../widgets/talmo_ui.dart';

/// FatSecret-style Food Diary with automatic KBZhU calculation by weight,
/// product name search, barcode number lookup (offline DB + opt-in Open Food Facts API).
class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  final _db = DbHelper.instance;
  final _searchCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _selectedMeal = 'Завтрак';
  List<FoodLogEntry> _dayEntries = [];
  List<FoodProduct> _searchResults = NutritionService.builtInFoods;
  bool _onlineEnabled = false;
  bool _busySearch = false;
  String? _statusNotice;
  bool _loading = true;

  int _goalKcal = 2400;
  int _goalProt = 140;
  int _goalFat = 70;
  int _goalCarb = 280;

  static const _meals = ['Завтрак', 'Обед', 'Ужин', 'Перекус'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _barcodeCtrl.dispose();
    super.dispose();
  }

  String _keyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() => _loading = true);
    final online = await NutritionService.instance.isOnlineLookupEnabled();
    final entries = await _db.getFoodLogsForDate(_keyOf(_selectedDate));
    final profile = await UserProfileSettings.load();
    final metrics = await _db.getBodyMetrics();

    double? weight;
    double? height;
    for (final m in metrics) {
      if (weight == null && m.metricName == 'Вес') weight = m.value;
      if (height == null && m.metricName == 'Рост') height = m.value;
    }

    int gKcal = 2400, gP = 140, gF = 70, gC = 280;
    if (weight != null && height != null && height > 0) {
      final calc = HealthCalculator.calculate(weightKg: weight, heightCm: height, profile: profile);
      gKcal = calc.targetCalories;
      gP = calc.proteinGrams;
      gF = calc.fatGrams;
      gC = calc.carbsGrams;
    }

    if (!mounted) return;
    setState(() {
      _onlineEnabled = online;
      _dayEntries = entries;
      _goalKcal = gKcal;
      _goalProt = gP;
      _goalFat = gF;
      _goalCarb = gC;
      _loading = false;
    });
  }

  Future<void> _doSearch() async {
    setState(() {
      _busySearch = true;
      _statusNotice = null;
    });
    final res = await NutritionService.instance.searchByName(_searchCtrl.text, allowOnline: _onlineEnabled);
    if (!mounted) return;
    setState(() {
      _searchResults = res.items;
      _statusNotice = res.notice;
      _busySearch = false;
    });
  }

  Future<void> _doBarcodeLookup() async {
    final code = _barcodeCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _busySearch = true;
      _statusNotice = null;
    });
    final res = await NutritionService.instance.lookupBarcode(code, allowOnline: _onlineEnabled);
    if (!mounted) return;
    setState(() {
      _busySearch = false;
      _statusNotice = res.message;
    });
    if (res.product != null) {
      await _openAddGramDialog(res.product!);
    }
  }

  Future<void> _openAddGramDialog(FoodProduct product) async {
    final c = PlannerColors.of(context);
    final gramCtrl = TextEditingController(text: '100');
    String meal = _selectedMeal;

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final g = double.tryParse(gramCtrl.text.replaceAll(',', '.')) ?? 0;
          final kcal = product.kcal100 * g / 100;
          final p = product.protein100 * g / 100;
          final f = product.fat100 * g / 100;
          final carb = product.carbs100 * g / 100;

          return AlertDialog(
            backgroundColor: c.surface,
            title: Text(product.name, style: TextStyle(color: c.ink, fontSize: 16.5)),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'На 100 г: ${product.kcal100.round()} ккал · Б ${product.protein100.toStringAsFixed(1)} · Ж ${product.fat100.toStringAsFixed(1)} · У ${product.carbs100.toStringAsFixed(1)}',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: gramCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setS(() {}),
                    decoration: const InputDecoration(labelText: 'Вес порции (грамм)'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: _meals.map((m) => ChoiceChip(label: Text(m), selected: meal == m, onSelected: (_) => setS(() => meal = m))).toList(),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      'Итого: ${kcal.round()} ккал · Б ${p.toStringAsFixed(1)} г · Ж ${f.toStringAsFixed(1)} г · У ${carb.toStringAsFixed(1)} г',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.ink),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
              FilledButton(
                onPressed: g > 0
                    ? () async {
                        await _db.addFoodLog(FoodLogEntry(
                          date: _keyOf(_selectedDate),
                          mealType: meal,
                          productName: product.name,
                          barcode: product.barcode,
                          grams: g,
                          kcal100: product.kcal100,
                          protein100: product.protein100,
                          fat100: product.fat100,
                          carbs100: product.carbs100,
                        ));
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      }
                    : null,
                child: const Text('Добавить'),
              ),
            ],
          );
        },
      ),
    );
    if (added == true) await _load();
  }

  Future<void> _openCustomProductDialog() async {
    final c = PlannerColors.of(context);
    final nameCtrl = TextEditingController();
    final bcCtrl = TextEditingController();
    final kcalCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    final fCtrl = TextEditingController();
    final cCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Новый продукт (на 100 г)', style: TextStyle(color: c.ink)),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Название продукта')),
                const SizedBox(height: 8),
                TextField(controller: bcCtrl, decoration: const InputDecoration(labelText: 'Штрихкод (необязательно)')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ккал'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: pCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Белки'))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: fCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Жиры'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: cCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Углеводы'))),
                ]),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Сохранить')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      double pv(TextEditingController ctrl) => double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? 0;
      final bc = bcCtrl.text.trim().isNotEmpty ? bcCtrl.text.trim() : 'custom_${DateTime.now().millisecondsSinceEpoch}';
      final prod = FoodProduct(
        barcode: bc,
        name: nameCtrl.text.trim(),
        kcal100: pv(kcalCtrl),
        protein100: pv(pCtrl),
        fat100: pv(fCtrl),
        carbs100: pv(cCtrl),
        source: 'custom',
      );
      await _db.cacheFoodProduct(prod);
      await _doSearch();
      await _openAddGramDialog(prod);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final narrow = MediaQuery.of(context).size.width < 940;

    double totalKcal = 0, totalP = 0, totalF = 0, totalC = 0;
    for (final e in _dayEntries) {
      totalKcal += e.calories;
      totalP += e.protein;
      totalF += e.fat;
      totalC += e.carbs;
    }

    final kcalPct = _goalKcal > 0 ? (totalKcal / _goalKcal * 100) : 0.0;

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Daily KBZhU Target Card (dark .card--ink spotlight)
        Container(
          decoration: c.card(inverted: true, radius: 24),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              DonutProgressChart(percent: kcalPct, size: 112, subtitle: 'ККАЛ', inverted: true, color: const Color(0xFF6AD092)),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${totalKcal.round()} / $_goalKcal ккал', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: c.inkCardText)),
                    Text('Осталось: ${(_goalKcal - totalKcal).round().clamp(0, 9999)} ккал', style: TextStyle(fontSize: 12, color: c.inkCardMuted)),
                    const SizedBox(height: 12),
                    AnimatedProgressBar(label: 'Белки', progress: totalP / _goalProt, valueText: '${totalP.round()} / $_goalProt г', color: const Color(0xFF5FA2E3), inverted: true, height: 7),
                    const SizedBox(height: 8),
                    AnimatedProgressBar(label: 'Жиры', progress: totalF / _goalFat, valueText: '${totalF.round()} / $_goalFat г', color: const Color(0xFFE5B85B), inverted: true, height: 7),
                    const SizedBox(height: 8),
                    AnimatedProgressBar(label: 'Углеводы', progress: totalC / _goalCarb, valueText: '${totalC.round()} / $_goalCarb г', color: const Color(0xFF6AD092), inverted: true, height: 7),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Meals List
        ..._meals.map((meal) {
          final items = _dayEntries.where((e) => e.mealType == meal).toList();
          final mealKcal = items.fold<double>(0, (s, e) => s + e.calories);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: c.card(radius: 20),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(meal, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink)),
                    const Spacer(),
                    Text('${mealKcal.round()} ккал', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted)),
                  ],
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  Text('Пока пусто — выберите продукт в поиске', style: TextStyle(fontSize: 12, color: c.muted))
                else
                  ...items.map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${e.productName} · ${e.grams.round()} г', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink)),
                                  Text(
                                    '${e.calories.round()} ккал (Б ${e.protein.toStringAsFixed(1)} / Ж ${e.fat.toStringAsFixed(1)} / У ${e.carbs.toStringAsFixed(1)})',
                                    style: TextStyle(fontSize: 11.5, color: c.muted),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close, size: 16, color: c.muted),
                              onPressed: () async {
                                await _db.deleteFoodLog(e.id!, e.date);
                                await _load();
                              },
                            ),
                          ],
                        ),
                      )),
              ],
            ),
          );
        }),
      ],
    );

    final rightColumn = Container(
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Поиск продукта и штрихкод', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink)),
              const Spacer(),
              OutlinedButton.icon(onPressed: _openCustomProductDialog, icon: const Icon(Icons.add, size: 15), label: const Text('Свой')),
            ],
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('Онлайн-база Open Food Facts (без API-ключа)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.ink)),
            subtitle: Text('Бесплатная открытая база штрихкодов. Выключена по умолчанию.', style: TextStyle(fontSize: 11, color: c.muted)),
            value: _onlineEnabled,
            onChanged: (v) async {
              await NutritionService.instance.setOnlineLookupEnabled(v);
              setState(() => _onlineEnabled = v);
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _barcodeCtrl,
                  keyboardType: TextInputType.number,
                  onSubmitted: (_) => _doBarcodeLookup(),
                  decoration: const InputDecoration(hintText: 'Номер штрихкода (EAN-13)', isDense: true, prefixIcon: Icon(Icons.qr_code_2, size: 18)),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _busySearch ? null : _doBarcodeLookup, child: const Text('Найти')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _doSearch(),
                  onChanged: (_) => _doSearch(),
                  decoration: const InputDecoration(hintText: 'Поиск по названию (напр. гречка)', isDense: true, prefixIcon: Icon(Icons.search, size: 18)),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _busySearch ? null : _doSearch, child: const Text('Поиск')),
            ],
          ),
          if (_busySearch) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
          if (_statusNotice != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_statusNotice!, style: TextStyle(fontSize: 12, color: c.good, fontWeight: FontWeight.w500)),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: _meals.map((m) => ChoiceChip(label: Text(m, style: const TextStyle(fontSize: 11.5)), selected: _selectedMeal == m, onSelected: (_) => setState(() => _selectedMeal = m))).toList(),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _searchResults.length,
              itemBuilder: (_, i) {
                final p = _searchResults[i];
                return InkWell(
                  onTap: () => _openAddGramDialog(p),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink)),
                              Text(
                                '100 г: ${p.kcal100.round()} ккал · Б ${p.protein100.toStringAsFixed(1)} · Ж ${p.fat100.toStringAsFixed(1)} · У ${p.carbs100.toStringAsFixed(1)}',
                                style: TextStyle(fontSize: 11.2, color: c.muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.add_circle_outline, size: 19, color: c.ink),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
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
                  title: 'Питание и КБЖУ',
                  subtitle: 'Автоматический расчёт калорий, белков, жиров и углеводов по весу продукта (как в FatSecret)',
                  infoButton: const InfoIconButton(
                    title: 'Дневник питания и КБЖУ',
                    summary: 'Считайте калории и БЖУ автоматически: выбирайте продукт из офлайн-базы или ищите по названию / штрихкоду через Open Food Facts.',
                    howToUse: [
                      'Выберите приём пищи (Завтрак, Обед, Ужин, Перекус).',
                      'Найдите продукт или введите цифры под штрихкодом, затем укажите вес в граммах — КБЖУ пересчитается автоматически.',
                      'Целевые нормы подтягиваются автоматически из раздела «Параметры».',
                    ],
                    note: 'Безопасность: Open Food Facts — открытая база без API-ключей, выключена по умолчанию. Найденные товары кэшируются в SQLite и дальше работают офлайн.',
                  ),
                  trailing: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 15),
                    label: Text(_keyOf(_selectedDate)),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        _selectedDate = picked;
                        await _load();
                      }
                    },
                  ),
                ),
                narrow
                    ? Column(children: [leftColumn, const SizedBox(height: 16), rightColumn])
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 52, child: leftColumn),
                        const SizedBox(width: 16),
                        Expanded(flex: 48, child: rightColumn),
                      ]),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
