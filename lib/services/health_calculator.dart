import 'package:shared_preferences/shared_preferences.dart';

enum FitnessGoalMode {
  none('none', 'Без цели', 'Просто отслеживать параметры без профицита/дефицита'),
  cut('cut', 'Похудение / сушка', 'Дефицит −18% калорий для снижения жира с сохранением мышц'),
  maintain('maintain', 'Поддержание формы', 'Баланс калорий на уровне TDEE для стабильного веса'),
  bulk('bulk', 'Набор массы', 'Умеренный профицит +12% калорий для чистого мышечного роста');

  final String key;
  final String label;
  final String description;
  const FitnessGoalMode(this.key, this.label, this.description);

  static FitnessGoalMode fromKey(String? key) {
    for (final m in values) {
      if (m.key == key) return m;
    }
    return FitnessGoalMode.none;
  }
}

enum ActivityLevel {
  sedentary(1.2, 'Минимальная', 'Сидячая работа, почти без тренировок'),
  light(1.375, 'Лёгкая', '1–3 лёгкие тренировки в неделю'),
  moderate(1.55, 'Средняя', '3–5 умеренных тренировок в неделю'),
  active(1.725, 'Высокая', '6–7 тренировок или физический труд'),
  athlete(1.9, 'Спортсмен', '2 тренировки в день / тяжёлый спорт');

  final double factor;
  final String label;
  final String subtitle;
  const ActivityLevel(this.factor, this.label, this.subtitle);

  static ActivityLevel fromFactor(double? f) {
    if (f == null) return ActivityLevel.moderate;
    ActivityLevel best = ActivityLevel.moderate;
    double bestDiff = 999;
    for (final a in values) {
      final d = (a.factor - f).abs();
      if (d < bestDiff) {
        bestDiff = d;
        best = a;
      }
    }
    return best;
  }
}

class UserProfileSettings {
  final String displayName;
  final String sex; // 'male' | 'female'
  final String? birthDateIso; // 'YYYY-MM-DD'
  final int age;
  final ActivityLevel activity;
  final FitnessGoalMode goal;
  final int waterGoalMl;
  final int stepsGoal;
  final double sleepGoalHours;
  final bool useSidebarNav;

  const UserProfileSettings({
    this.displayName = '',
    this.sex = 'male',
    this.birthDateIso,
    this.age = 20,
    this.activity = ActivityLevel.moderate,
    this.goal = FitnessGoalMode.none,
    this.waterGoalMl = 2500,
    this.stepsGoal = 10000,
    this.sleepGoalHours = 8.0,
    this.useSidebarNav = false,
  });

  int get exactAge {
    if (birthDateIso == null || birthDateIso!.isEmpty) return age;
    final dob = DateTime.tryParse(birthDateIso!);
    if (dob == null) return age;
    final now = DateTime.now();
    int years = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years.clamp(12, 110);
  }

  UserProfileSettings copyWith({
    String? displayName,
    String? sex,
    String? birthDateIso,
    bool clearBirthDate = false,
    int? age,
    ActivityLevel? activity,
    FitnessGoalMode? goal,
    int? waterGoalMl,
    int? stepsGoal,
    double? sleepGoalHours,
    bool? useSidebarNav,
  }) {
    return UserProfileSettings(
      displayName: displayName ?? this.displayName,
      sex: sex ?? this.sex,
      birthDateIso: clearBirthDate ? null : (birthDateIso ?? this.birthDateIso),
      age: age ?? this.age,
      activity: activity ?? this.activity,
      goal: goal ?? this.goal,
      waterGoalMl: waterGoalMl ?? this.waterGoalMl,
      stepsGoal: stepsGoal ?? this.stepsGoal,
      sleepGoalHours: sleepGoalHours ?? this.sleepGoalHours,
      useSidebarNav: useSidebarNav ?? this.useSidebarNav,
    );
  }

  static Future<UserProfileSettings> load() async {
    final p = await SharedPreferences.getInstance();
    return UserProfileSettings(
      displayName: p.getString('profile_name') ?? '',
      sex: p.getString('profile_sex') ?? 'male',
      birthDateIso: p.getString('profile_dob'),
      age: p.getInt('profile_age') ?? 20,
      activity: ActivityLevel.fromFactor(p.getDouble('profile_activity')),
      goal: FitnessGoalMode.fromKey(p.getString('profile_goal')),
      waterGoalMl: (p.getInt('goal_water_ml') ?? 2500).clamp(500, 8000),
      stepsGoal: (p.getInt('goal_steps') ?? 10000).clamp(1000, 50000),
      sleepGoalHours: (p.getDouble('goal_sleep_h') ?? 8.0).clamp(5.0, 12.0),
      useSidebarNav: p.getBool('ui_use_sidebar') ?? false,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('profile_name', displayName.trim());
    await p.setString('profile_sex', sex);
    if (birthDateIso != null && birthDateIso!.isNotEmpty) {
      await p.setString('profile_dob', birthDateIso!);
    } else {
      await p.remove('profile_dob');
    }
    await p.setInt('profile_age', exactAge.clamp(12, 110));
    await p.setDouble('profile_activity', activity.factor);
    await p.setString('profile_goal', goal.key);
    await p.setInt('goal_water_ml', waterGoalMl.clamp(500, 8000));
    await p.setInt('goal_steps', stepsGoal.clamp(1000, 50000));
    await p.setDouble('goal_sleep_h', sleepGoalHours.clamp(5.0, 12.0));
    await p.setBool('ui_use_sidebar', useSidebarNav);
  }
}

class HealthCalculation {
  final double bmi;
  final String bmiCategory;
  final double bmr;
  final double tdee;
  final int targetCalories;
  final int proteinGrams;
  final int fatGrams;
  final int carbsGrams;
  final double proteinPerKg;
  final double fatPerKg;
  final int waterRecommendedMl;
  final double? waistToHeight;
  final double? waistToHip;
  final double? chestToWaist;
  final String smartAdvice;

  const HealthCalculation({
    required this.bmi,
    required this.bmiCategory,
    required this.bmr,
    required this.tdee,
    required this.targetCalories,
    required this.proteinGrams,
    required this.fatGrams,
    required this.carbsGrams,
    required this.proteinPerKg,
    required this.fatPerKg,
    required this.waterRecommendedMl,
    this.waistToHeight,
    this.waistToHip,
    this.chestToWaist,
    required this.smartAdvice,
  });
}

/// Evidence-based anthropometric & nutrition calculator.
/// Sources:
/// 1. Mifflin MD et al. (1990), AJCN — BMR predictive equation.
/// 2. WHO BMI Classification & Waist-to-Height screening thresholds.
/// 3. ISSN Position Stand: Protein & Exercise (Jäger et al., 2017) — 1.4–2.0 g/kg/day.
///
/// NOTE: Outputs are informational estimates, NOT medical advice or diagnosis.
class HealthCalculator {
  static String bmiCategory(double bmi) {
    if (bmi < 18.5) return 'Недостаточная масса (ВОЗ)';
    if (bmi < 25.0) return 'Нормальный диапазон (ВОЗ)';
    if (bmi < 30.0) return 'Избыточная масса (ВОЗ)';
    return 'Ожирение (ВОЗ)';
  }

  static HealthCalculation calculate({
    required double weightKg,
    required double heightCm,
    required UserProfileSettings profile,
    double? waistCm,
    double? hipsCm,
    double? chestCm,
  }) {
    final hM = heightCm / 100.0;
    final bmi = weightKg / (hM * hM);

    // Mifflin–St Jeor (1990) using exact age from DOB
    final base = 10.0 * weightKg + 6.25 * heightCm - 5.0 * profile.exactAge;
    final bmr = profile.sex == 'female' ? base - 161.0 : base + 5.0;
    final tdee = bmr * profile.activity.factor;

    double calFactor;
    double pPerKg;
    double fPerKg;
    String advice;

    switch (profile.goal) {
      case FitnessGoalMode.bulk:
        calFactor = 1.12;
        pPerKg = 1.8;
        fPerKg = 0.85;
        advice =
            'Для чистого набора массы заложен умеренный профицит +12%. Белок 1.8 г/кг (диапазон ISSN 1.6–2.2 г/кг), жиры ~0.85 г/кг (не ниже 0.6 г/кг), остальное — углеводы для энергии на тренировках.';
        break;
      case FitnessGoalMode.cut:
        calFactor = 0.82;
        pPerKg = 2.0;
        fPerKg = 0.8;
        advice =
            'Для сушки применён умеренный дефицит −18%. Белок повышен до 2.0 г/кг для защиты мышц, жиры ~0.8 г/кг. Оптимальный темп — 0.5–1% веса тела в неделю.';
        break;
      case FitnessGoalMode.maintain:
      case FitnessGoalMode.none:
        calFactor = 1.0;
        pPerKg = 1.6;
        fPerKg = 0.9;
        advice = profile.goal == FitnessGoalMode.none
            ? 'Цель не выбрана — показан базовый ориентир поддержки веса (TDEE). При желании выберите цель выше для расчёта профицита или дефицита.'
            : 'Калорийность равна вашей расчётной норме поддержки (TDEE). Белок 1.6 г/кг и жиры 0.9 г/кг поддерживают восстановление и стабильную энергию.';
        break;
    }

    final targetCalories = (tdee * calFactor).round().clamp(1200, 6500);
    final proteinG = (weightKg * pPerKg).round();
    final fatG = (weightKg * fPerKg).round().clamp((weightKg * 0.6).round(), 160);
    final remainingKcal = targetCalories - (proteinG * 4 + fatG * 9);
    final carbsG = (remainingKcal / 4.0).round().clamp(50, 900);

    final waterRec = (weightKg * 33).round().clamp(1500, 4500);

    final wth = (waistCm != null && heightCm > 0) ? waistCm / heightCm : null;
    final wthip = (waistCm != null && hipsCm != null && hipsCm > 0) ? waistCm / hipsCm : null;
    final ctw = (chestCm != null && waistCm != null && waistCm > 0) ? chestCm / waistCm : null;

    return HealthCalculation(
      bmi: bmi,
      bmiCategory: bmiCategory(bmi),
      bmr: bmr,
      tdee: tdee,
      targetCalories: targetCalories,
      proteinGrams: proteinG,
      fatGrams: fatG,
      carbsGrams: carbsG,
      proteinPerKg: pPerKg,
      fatPerKg: fPerKg,
      waterRecommendedMl: waterRec,
      waistToHeight: wth,
      waistToHip: wthip,
      chestToWaist: ctw,
      smartAdvice: advice,
    );
  }
}
