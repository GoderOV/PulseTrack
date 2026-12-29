import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../data/db_helper.dart';
import 'health_calculator.dart';
import 'secure_keys_service.dart';

class AiInsight {
  final String title;
  final String body;
  final String category; // 'sleep' | 'sport' | 'nutrition' | 'habits'
  const AiInsight({required this.title, required this.body, required this.category});
}

/// Hybrid AI Coach:
/// 1. Local Smart Analyzer (100% offline, zero API keys): analyzes real SQLite data.
/// 2. Optional BYOK Gemini API mode: uses user's own API key stored in OS Keychain (`flutter_secure_storage`).
class AiCoachService {
  static final AiCoachService instance = AiCoachService._();
  AiCoachService._();

  static const keyGeminiApi = 'pt_gemini_api_key';
  static const _aiEnabledPref = 'pt_ai_cloud_enabled';

  Future<bool> isCloudAiEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_aiEnabledPref) ?? false;
  }

  Future<void> setCloudAiEnabled(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_aiEnabledPref, v);
  }

  /// Generates instant, personalized insights from local SQLite data without internet.
  Future<List<AiInsight>> generateLocalInsights() async {
    final db = DbHelper.instance;
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final profile = await UserProfileSettings.load();
    final habits = await db.getHabits();
    final habitLogs = await db.getHabitLogsForMonth(now.year, now.month);
    final sleepYear = await db.getSleepForYear(now.year);
    final workouts = await db.getWorkouts(year: now.year);
    final water = await db.getWaterForDate(todayKey);
    final steps = await db.getStepsForDate(todayKey);
    final nutr = await db.getNutritionForDate(todayKey);
    final metrics = await db.getBodyMetrics();

    final insights = <AiInsight>[];

    // Sleep analysis
    if (sleepYear.isNotEmpty) {
      final avgSleep = sleepYear.values.fold<double>(0, (s, e) => s + e.estimatedHours) / sleepYear.length;
      if (avgSleep < 7.0) {
        insights.add(AiInsight(
          category: 'sleep',
          title: 'Недосып снижает восстановление',
          body: 'Средний сон сейчас ${avgSleep.toStringAsFixed(1)} ч. Для прогресса в зале и концентрации цельтесь в 7.5–8.5 ч — попробуйте сдвинуть отбой на 30 мин раньше.',
        ));
      } else {
        insights.add(AiInsight(
          category: 'sleep',
          title: 'Отличная база сна (${avgSleep.toStringAsFixed(1)} ч)',
          body: 'Регулярный сон помогает удерживать кортизол в норме и ускоряет восстановление мышц.',
        ));
      }
    } else {
      insights.add(const AiInsight(
        category: 'sleep',
        title: 'Начните отмечать сон',
        body: 'Подвигайте циферблат сна на главном экране — через 5–7 дней система покажет ваш точный тренд восстановления.',
      ));
    }

    // Hydration & Steps
    final waterPct = (water / profile.waterGoalMl * 100).round();
    if (now.hour >= 14 && waterPct < 45) {
      insights.add(AiInsight(
        category: 'habits',
        title: 'Воды пока $waterPct% от нормы',
        body: 'Выпейте 250–500 мл сейчас: даже лёгкое обезвоживание снижает силовые показатели и фокус.',
      ));
    }

    // Muscle balance analysis
    int push = 0, pull = 0, legs = 0;
    for (final w in workouts) {
      final ex = w.exercise.toLowerCase();
      if (ex.contains('отжим') || ex.contains('жим') || ex.contains('брусь')) push++;
      if (ex.contains('подтяг') || ex.contains('тяг')) pull++;
      if (ex.contains('присед') || ex.contains('бег') || ex.contains('станов')) legs++;
    }
    if (workouts.isNotEmpty && (push > pull * 2 || legs == 0)) {
      insights.add(AiInsight(
        category: 'sport',
        title: 'Баланс мышечных групп',
        body: legs == 0
            ? 'В этом году ещё нет упражнений на ноги. Добавьте приседания, становую или бег для гармоничного развития.'
            : 'Жимовых движений заметно больше, чем тяговых ($push против $pull). Добавьте подтягивания или тяги для осанки и плеч.',
      ));
    }

    // Nutrition & Body Metrics
    double? weight, height;
    for (final m in metrics) {
      if (weight == null && m.metricName == 'Вес') weight = m.value;
      if (height == null && m.metricName == 'Рост') height = m.value;
    }
    if (weight != null && height != null && height > 0) {
      final calc = HealthCalculator.calculate(weightKg: weight, heightCm: height, profile: profile);
      if (nutr != null && nutr.calories > 0) {
        final diff = calc.targetCalories - nutr.calories;
        insights.add(AiInsight(
          category: 'nutrition',
          title: 'Питание: ${nutr.calories} / ${calc.targetCalories} ккал',
          body: diff > 250
              ? 'До дневной цели осталось ~$diff ккал и ${ (calc.proteinGrams - nutr.protein).clamp(0, 300) } г белка.'
              : (diff < -250
                  ? 'Сегодня профицит выше расчётной цели на ${diff.abs()} ккал.'
                  : 'Вы идеально попадаете в расчётный коридор калорий под цель «${profile.goal.label}».'),
        ));
      }
    }

    // Habits consistency
    final todayDone = habitLogs[todayKey]?.length ?? 0;
    if (habits.isNotEmpty && todayDone < habits.length) {
      insights.add(AiInsight(
        category: 'habits',
        title: 'До закрытия дня: ${habits.length - todayDone} прив.',
        body: 'Шагов сегодня: $steps / ${profile.stepsGoal}. Закройте оставшиеся пункты до вечера, чтобы удержать серию.',
      ));
    }

    return insights;
  }

  /// Optional BYOK Gemini request using user's own API key from OS Keychain.
  Future<String> askCloudCoach(String question) async {
    final enabled = await isCloudAiEnabled();
    if (!enabled) {
      return 'Облачный ИИ выключен. Включите его в Настройках и добавьте свой Gemini API Key (хранится только в системном Keychain).';
    }
    final apiKey = await SecureKeysService.instance.read(keyGeminiApi);
    if (apiKey == null || apiKey.isEmpty) {
      return 'Не найден Gemini API Key. Добавьте его в Настройках → Интеграции и ИИ.';
    }

    final localSummary = (await generateLocalInsights()).map((e) => '- ${e.title}: ${e.body}').join('\n');
    final prompt =
        'Ты — персональный фитнес- и лайф-коуч в приложении PulseTrack. Отвечай кратко, по делу, на русском языке, с оговоркой что советы носят рекомендательный характер.\n'
        'Текущая сводка пользователя:\n$localSummary\n\nВопрос пользователя: $question';

    try {
      final uri = Uri.https('generativelanguage.googleapis.com', '/v1beta/models/gemini-2.5-flash:generateContent', {'key': apiKey});
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt}
                  ]
                }
              ],
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (res.statusCode != 200) {
        return 'Ошибка API (${res.statusCode}). Проверьте корректность ключа в Настройках.';
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = data['candidates'] as List?;
      if (candidates != null && candidates.isNotEmpty) {
        final content = candidates.first['content'] as Map<String, dynamic>?;
        final parts = content?['parts'] as List?;
        if (parts != null && parts.isNotEmpty) {
          return (parts.first['text'] as String?)?.trim() ?? 'Пустой ответ.';
        }
      }
      return 'Не удалось разобрать ответ модели.';
    } catch (_) {
      return 'Не удалось подключиться к Gemini API. Проверьте интернет или используйте локальный ИИ-анализ.';
    }
  }
}
