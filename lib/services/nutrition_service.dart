import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../data/db_helper.dart';
import '../models/models.dart';

/// Nutrition lookup service combining:
/// 1. Built-in offline food database (instant, zero network).
/// 2. Local SQLite `food_cache` (remembers custom & previously fetched products).
/// 3. Opt-in Open Food Facts API v2 (free, keyless, open-source ODbL) for barcode & search.
class NutritionService {
  static final NutritionService instance = NutritionService._();
  NutritionService._();

  static const _onlineEnabledKey = 'nutrition_online_off_enabled';
  static const _userAgent = 'PulseTrack/2.0 (OpenSource Personal Tracker; https://github.com/GoderOV/PulseTrack)';

  Future<bool> isOnlineLookupEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_onlineEnabledKey) ?? false; // Strictly opt-in by default
  }

  Future<void> setOnlineLookupEnabled(bool enabled) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_onlineEnabledKey, enabled);
  }

  static const List<FoodProduct> builtInFoods = [
    FoodProduct(barcode: 'local_chicken', name: 'Куриная грудка (сырая)', kcal100: 113, protein100: 23.6, fat100: 1.9, carbs100: 0.4),
    FoodProduct(barcode: 'local_chicken_boiled', name: 'Куриная грудка (отварная)', kcal100: 137, protein100: 29.8, fat100: 1.8, carbs100: 0.0),
    FoodProduct(barcode: 'local_turkey', name: 'Индейка (филе)', kcal100: 114, protein100: 21.6, fat100: 2.5, carbs100: 0.0),
    FoodProduct(barcode: 'local_beef', name: 'Говядина (постная)', kcal100: 158, protein100: 22.0, fat100: 7.5, carbs100: 0.0),
    FoodProduct(barcode: 'local_salmon', name: 'Лосось / сёмга', kcal100: 208, protein100: 20.0, fat100: 13.0, carbs100: 0.0),
    FoodProduct(barcode: 'local_tuna', name: 'Тунец (в собств. соку)', kcal100: 101, protein100: 23.0, fat100: 0.9, carbs100: 0.0),
    FoodProduct(barcode: 'local_egg', name: 'Яйцо куриное', kcal100: 157, protein100: 12.7, fat100: 11.5, carbs100: 0.7),
    FoodProduct(barcode: 'local_egg_white', name: 'Яичный белок', kcal100: 52, protein100: 11.0, fat100: 0.2, carbs100: 0.7),
    FoodProduct(barcode: 'local_tvorog_5', name: 'Творог 5%', kcal100: 121, protein100: 16.0, fat100: 5.0, carbs100: 3.0),
    FoodProduct(barcode: 'local_tvorog_0', name: 'Творог обезжиренный 0.5%', kcal100: 71, protein100: 16.5, fat100: 0.5, carbs100: 1.5),
    FoodProduct(barcode: 'local_greek_yogurt', name: 'Йогурт греческий 2%', kcal100: 73, protein100: 8.5, fat100: 2.0, carbs100: 4.5),
    FoodProduct(barcode: 'local_milk_25', name: 'Молоко 2.5%', kcal100: 52, protein100: 2.9, fat100: 2.5, carbs100: 4.7),
    FoodProduct(barcode: 'local_kefir', name: 'Кефир 2.5%', kcal100: 50, protein100: 2.9, fat100: 2.5, carbs100: 4.0),
    FoodProduct(barcode: 'local_cheese', name: 'Сыр твёрдый (Российский)', kcal100: 363, protein100: 24.1, fat100: 29.5, carbs100: 0.0),
    FoodProduct(barcode: 'local_whey', name: 'Сывороточный протеин (порошок)', kcal100: 390, protein100: 78.0, fat100: 5.0, carbs100: 7.0),
    FoodProduct(barcode: 'local_oats', name: 'Овсяные хлопья (сухие)', kcal100: 352, protein100: 12.3, fat100: 6.2, carbs100: 61.8),
    FoodProduct(barcode: 'local_buckwheat_dry', name: 'Гречка (сухая)', kcal100: 313, protein100: 12.6, fat100: 3.3, carbs100: 62.1),
    FoodProduct(barcode: 'local_buckwheat_boiled', name: 'Гречка (отварная)', kcal100: 110, protein100: 4.2, fat100: 1.1, carbs100: 21.3),
    FoodProduct(barcode: 'local_rice_dry', name: 'Рис белый (сухой)', kcal100: 344, protein100: 6.7, fat100: 0.7, carbs100: 78.9),
    FoodProduct(barcode: 'local_rice_boiled', name: 'Рис отварной', kcal100: 130, protein100: 2.7, fat100: 0.3, carbs100: 28.2),
    FoodProduct(barcode: 'local_pasta_dry', name: 'Макароны тв. сортов (сухие)', kcal100: 344, protein100: 12.0, fat100: 1.5, carbs100: 70.5),
    FoodProduct(barcode: 'local_potato', name: 'Картофель отварной', kcal100: 82, protein100: 2.0, fat100: 0.1, carbs100: 18.0),
    FoodProduct(barcode: 'local_bread_wg', name: 'Хлеб цельнозерновой', kcal100: 247, protein100: 10.0, fat100: 3.2, carbs100: 43.0),
    FoodProduct(barcode: 'local_banana', name: 'Банан', kcal100: 96, protein100: 1.5, fat100: 0.2, carbs100: 21.8),
    FoodProduct(barcode: 'local_apple', name: 'Яблоко', kcal100: 47, protein100: 0.4, fat100: 0.4, carbs100: 9.8),
    FoodProduct(barcode: 'local_orange', name: 'Апельсин', kcal100: 43, protein100: 0.9, fat100: 0.2, carbs100: 8.1),
    FoodProduct(barcode: 'local_berries', name: 'Ягоды (смесь)', kcal100: 45, protein100: 1.0, fat100: 0.4, carbs100: 9.0),
    FoodProduct(barcode: 'local_avocado', name: 'Авокадо', kcal100: 160, protein100: 2.0, fat100: 14.7, carbs100: 8.5),
    FoodProduct(barcode: 'local_cucumber', name: 'Огурец', kcal100: 15, protein100: 0.8, fat100: 0.1, carbs100: 2.8),
    FoodProduct(barcode: 'local_tomato', name: 'Помидор', kcal100: 20, protein100: 1.1, fat100: 0.2, carbs100: 3.7),
    FoodProduct(barcode: 'local_broccoli', name: 'Брокколи', kcal100: 34, protein100: 2.8, fat100: 0.4, carbs100: 6.6),
    FoodProduct(barcode: 'local_almonds', name: 'Миндаль', kcal100: 609, protein100: 18.6, fat100: 53.7, carbs100: 13.0),
    FoodProduct(barcode: 'local_walnut', name: 'Грецкий орех', kcal100: 654, protein100: 15.2, fat100: 65.2, carbs100: 7.0),
    FoodProduct(barcode: 'local_pb', name: 'Арахисовая паста', kcal100: 588, protein100: 25.0, fat100: 50.0, carbs100: 20.0),
    FoodProduct(barcode: 'local_olive_oil', name: 'Оливковое масло', kcal100: 884, protein100: 0.0, fat100: 100.0, carbs100: 0.0),
    FoodProduct(barcode: 'local_honey', name: 'Мёд', kcal100: 304, protein100: 0.3, fat100: 0.0, carbs100: 82.4),
    FoodProduct(barcode: 'local_dark_choc', name: 'Тёмный шоколад 70%', kcal100: 598, protein100: 7.8, fat100: 42.6, carbs100: 45.9),
  ];

  /// Searches local DB + SQLite cache first, then optionally queries Open Food Facts.
  Future<({List<FoodProduct> items, String? notice})> searchByName(String query, {bool allowOnline = false}) async {
    final q = query.trim().toLowerCase();
    final cached = await DbHelper.instance.searchCachedFoods(query);
    final builtIn = builtInFoods.where((f) => q.isEmpty || f.name.toLowerCase().contains(q)).toList();

    final seen = <String>{};
    final combined = <FoodProduct>[];
    for (final f in [...cached, ...builtIn]) {
      if (seen.add(f.barcode)) combined.add(f);
    }

    if (!allowOnline || q.length < 2) {
      return (items: combined, notice: null);
    }

    try {
      final uri = Uri.https('world.openfoodfacts.org', '/cgi/search.pl', {
        'search_terms': query.trim(),
        'search_simple': '1',
        'action': 'process',
        'json': '1',
        'page_size': '15',
        'fields': 'code,product_name,product_name_ru,nutriments',
      });
      final res = await http.get(uri, headers: {'User-Agent': _userAgent}).timeout(const Duration(seconds: 9));
      if (res.statusCode != 200) {
        return (items: combined, notice: 'Open Food Facts ответил кодом ${res.statusCode}. Показаны локальные продукты.');
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (json['products'] as List?) ?? [];
      int added = 0;
      for (final raw in list) {
        if (raw is! Map<String, dynamic>) continue;
        final p = _parseOffProduct(raw);
        if (p != null && seen.add(p.barcode)) {
          combined.add(p);
          await DbHelper.instance.cacheFoodProduct(p);
          added++;
        }
      }
      return (items: combined, notice: added > 0 ? 'Найдено в Open Food Facts: $added' : 'В Open Food Facts новых совпадений не найдено.');
    } catch (_) {
      return (items: combined, notice: 'Нет доступа к Open Food Facts (проверьте интернет). Показана офлайн-база.');
    }
  }

  /// Looks up a product by exact barcode (checks cache first, then Open Food Facts if online enabled).
  Future<({FoodProduct? product, String message})> lookupBarcode(String rawBarcode, {bool allowOnline = false}) async {
    final code = rawBarcode.replaceAll(RegExp(r'\D'), '');
    if (code.length < 6) {
      return (product: null, message: 'Введите минимум 6 цифр штрихкода');
    }

    final cached = await DbHelper.instance.getCachedFoodByBarcode(code);
    if (cached != null) {
      return (product: cached, message: 'Найдено в локальном кэше');
    }

    if (!allowOnline) {
      return (product: null, message: 'Штрихкод не найден локально. Включите онлайн-поиск Open Food Facts в Настройках или кнопке выше.');
    }

    try {
      final uri = Uri.https('world.openfoodfacts.org', '/api/v2/product/$code.json', {
        'fields': 'code,product_name,product_name_ru,nutriments',
      });
      final res = await http.get(uri, headers: {'User-Agent': _userAgent}).timeout(const Duration(seconds: 9));
      if (res.statusCode == 404) {
        return (product: null, message: 'Товар со штрихкодом $code не найден в Open Food Facts.');
      }
      if (res.statusCode != 200) {
        return (product: null, message: 'Ошибка сервера Open Food Facts (${res.statusCode}).');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['status'] != 1 || data['product'] is! Map<String, dynamic>) {
        return (product: null, message: 'Товар $code отсутствует в базе Open Food Facts.');
      }
      final parsed = _parseOffProduct(data['product'] as Map<String, dynamic>, fallbackBarcode: code);
      if (parsed == null) {
        return (product: null, message: 'У товара найдено название, но нет данных КБЖУ.');
      }
      await DbHelper.instance.cacheFoodProduct(parsed);
      return (product: parsed, message: 'Загружено из Open Food Facts и сохранено локально');
    } catch (_) {
      return (product: null, message: 'Ошибка соединения. Проверьте интернет или добавьте продукт вручную.');
    }
  }

  FoodProduct? _parseOffProduct(Map<String, dynamic> map, {String? fallbackBarcode}) {
    final code = (map['code']?.toString().trim() ?? fallbackBarcode ?? '');
    final ruName = map['product_name_ru']?.toString().trim() ?? '';
    final enName = map['product_name']?.toString().trim() ?? '';
    final name = ruName.isNotEmpty ? ruName : enName;
    if (code.isEmpty || name.isEmpty) return null;

    final n = map['nutriments'];
    if (n is! Map<String, dynamic>) return null;

    double numVal(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? 0.0;
      return 0.0;
    }

    final kcal = numVal(n['energy-kcal_100g'] ?? n['energy-kcal']);
    final prot = numVal(n['proteins_100g'] ?? n['proteins']);
    final fat = numVal(n['fat_100g'] ?? n['fat']);
    final carb = numVal(n['carbohydrates_100g'] ?? n['carbohydrates']);
    if (kcal <= 0 && prot <= 0 && fat <= 0 && carb <= 0) return null;

    return FoodProduct(
      barcode: code,
      name: name,
      kcal100: kcal > 0 ? kcal : (prot * 4 + fat * 9 + carb * 4),
      protein100: prot,
      fat100: fat,
      carbs100: carb,
      source: 'openfoodfacts',
    );
  }
}
