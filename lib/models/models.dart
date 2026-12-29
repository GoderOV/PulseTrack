import 'package:flutter/material.dart';

enum SleepLevel {
  red('red', 'Красный', 'Менее 6 часов (< 6 ч)', 5.2, Color(0xFFEF4444)),
  yellow('yellow', 'Жёлтый', '6 – 7 часов', 6.5, Color(0xFFFACC15)),
  lime('lime', 'Салатовый', '7 – 8 часов', 7.5, Color(0xFF84CC16)),
  green('green', 'Зелёный', '8 часов и более (8+ ч)', 8.3, Color(0xFF16A34A));

  final String key;
  final String title;
  final String subtitle;
  final double estimatedHours;
  final Color color;

  const SleepLevel(this.key, this.title, this.subtitle, this.estimatedHours, this.color);

  static SleepLevel? fromKey(String? key) {
    if (key == null) return null;
    for (final lvl in values) {
      if (lvl.key == key) return lvl;
    }
    return null;
  }
}

class Habit {
  final int? id;
  final String name;
  final String category;

  Habit({this.id, required this.name, required this.category});

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'category': category,
      };

  factory Habit.fromMap(Map<String, dynamic> map) => Habit(
        id: map['id'] as int?,
        name: map['name'] as String,
        category: map['category'] as String,
      );
}

class WorkoutEntry {
  final int? id;
  final String date;
  final String exercise;
  final int sets;
  final int reps;
  final double weightKg;

  WorkoutEntry({
    this.id,
    required this.date,
    required this.exercise,
    required this.sets,
    required this.reps,
    required this.weightKg,
  });

  int get totalReps => sets * reps;
  double get tonnage => sets * reps * weightKg;

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'date': date,
        'exercise': exercise,
        'sets': sets,
        'reps': reps,
        'weight_kg': weightKg,
      };

  factory WorkoutEntry.fromMap(Map<String, dynamic> map) => WorkoutEntry(
        id: map['id'] as int?,
        date: map['date'] as String,
        exercise: map['exercise'] as String,
        sets: (map['sets'] as num).toInt(),
        reps: (map['reps'] as num).toInt(),
        weightKg: (map['weight_kg'] as num).toDouble(),
      );
}

class CustomExercise {
  final int? id;
  final String name;
  final String muscleGroup; // 'Грудь', 'Спина / Руки', 'Кор', 'Ноги', 'Кардио'
  final int defaultSets;
  final int defaultReps;

  CustomExercise({
    this.id,
    required this.name,
    required this.muscleGroup,
    this.defaultSets = 3,
    this.defaultReps = 12,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'muscle_group': muscleGroup,
        'default_sets': defaultSets,
        'default_reps': defaultReps,
      };

  factory CustomExercise.fromMap(Map<String, dynamic> map) => CustomExercise(
        id: map['id'] as int?,
        name: map['name'] as String,
        muscleGroup: (map['muscle_group'] as String?) ?? 'Грудь',
        defaultSets: (map['default_sets'] as num?)?.toInt() ?? 3,
        defaultReps: (map['default_reps'] as num?)?.toInt() ?? 12,
      );
}

class ProgramExercise {
  final String name;
  final int sets;
  final String repsRange;
  final String rest;

  const ProgramExercise({
    required this.name,
    required this.sets,
    required this.repsRange,
    this.rest = '90 сек',
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'sets': sets,
        'repsRange': repsRange,
        'rest': rest,
      };

  factory ProgramExercise.fromJson(Map<String, dynamic> j) => ProgramExercise(
        name: (j['name'] as String?) ?? '',
        sets: (j['sets'] as num?)?.toInt() ?? 3,
        repsRange: (j['repsRange'] as String?) ?? '10–12',
        rest: (j['rest'] as String?) ?? '90 сек',
      );
}

class ProgramDay {
  final String title;
  final List<ProgramExercise> exercises;

  const ProgramDay({required this.title, required this.exercises});

  Map<String, dynamic> toJson() => {
        'title': title,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  factory ProgramDay.fromJson(Map<String, dynamic> j) => ProgramDay(
        title: (j['title'] as String?) ?? 'День',
        exercises: ((j['exercises'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ProgramExercise.fromJson)
            .toList(),
      );
}

class WorkoutProgram {
  final int? id;
  final String name;
  final String goal;
  final int daysPerWeek;
  final String planJson;

  WorkoutProgram({
    this.id,
    required this.name,
    required this.goal,
    required this.daysPerWeek,
    required this.planJson,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'goal': goal,
        'days_per_week': daysPerWeek,
        'plan_json': planJson,
      };

  factory WorkoutProgram.fromMap(Map<String, dynamic> map) => WorkoutProgram(
        id: map['id'] as int?,
        name: map['name'] as String,
        goal: (map['goal'] as String?) ?? 'Сила и форма',
        daysPerWeek: (map['days_per_week'] as num?)?.toInt() ?? 3,
        planJson: (map['plan_json'] as String?) ?? '[]',
      );
}

class BodyMetricEntry {
  final int? id;
  final String date;
  final String metricName;
  final double value;
  final String unit;

  BodyMetricEntry({
    this.id,
    required this.date,
    required this.metricName,
    required this.value,
    required this.unit,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'date': date,
        'metric_name': metricName,
        'value': value,
        'unit': unit,
      };

  factory BodyMetricEntry.fromMap(Map<String, dynamic> map) => BodyMetricEntry(
        id: map['id'] as int?,
        date: map['date'] as String,
        metricName: map['metric_name'] as String,
        value: (map['value'] as num).toDouble(),
        unit: map['unit'] as String,
      );
}

class CalendarTask {
  final int? id;
  final String date;
  final String title;
  final bool isDone;
  final String note;
  final String startTime; // '' or 'HH:mm'
  final String endTime; // '' or 'HH:mm'
  final String eventType; // 'task' | 'event' | 'workout' | 'deadline'
  final int colorValue;
  final int priority; // 1=low, 2=medium, 3=high, 4=urgent (Todoist-style)
  final String recurrence; // 'none' | 'daily' | 'weekly' | 'monthly'
  final String label;

  CalendarTask({
    this.id,
    required this.date,
    required this.title,
    this.isDone = false,
    this.note = '',
    this.startTime = '',
    this.endTime = '',
    this.eventType = 'task',
    this.colorValue = 0xFFA8322B,
    this.priority = 2,
    this.recurrence = 'none',
    this.label = '',
  });

  bool get isTimed => startTime.isNotEmpty;

  String get priorityLabel {
    switch (priority) {
      case 4:
        return 'Срочный';
      case 3:
        return 'Высокий';
      case 1:
        return 'Низкий';
      default:
        return 'Средний';
    }
  }

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'date': date,
        'title': title,
        'is_done': isDone ? 1 : 0,
        'note': note,
        'start_time': startTime,
        'end_time': endTime,
        'event_type': eventType,
        'color_value': colorValue,
        'priority': priority,
        'recurrence': recurrence,
        'label': label,
      };

  factory CalendarTask.fromMap(Map<String, dynamic> map) => CalendarTask(
        id: map['id'] as int?,
        date: map['date'] as String,
        title: map['title'] as String,
        isDone: ((map['is_done'] as num?)?.toInt() ?? 0) == 1,
        note: (map['note'] as String?) ?? '',
        startTime: (map['start_time'] as String?) ?? '',
        endTime: (map['end_time'] as String?) ?? '',
        eventType: (map['event_type'] as String?) ?? 'task',
        colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFFA8322B,
        priority: (map['priority'] as num?)?.toInt() ?? 2,
        recurrence: (map['recurrence'] as String?) ?? 'none',
        label: (map['label'] as String?) ?? '',
      );
}

class NutritionLog {
  final String date;
  final int calories;
  final int protein;
  final int fat;
  final int carbs;

  NutritionLog({
    required this.date,
    required this.calories,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  Map<String, dynamic> toMap() => {
        'date': date,
        'calories': calories,
        'protein': protein,
        'fat': fat,
        'carbs': carbs,
      };

  factory NutritionLog.fromMap(Map<String, dynamic> map) => NutritionLog(
        date: map['date'] as String,
        calories: (map['calories'] as num).toInt(),
        protein: (map['protein'] as num).toInt(),
        fat: (map['fat'] as num).toInt(),
        carbs: (map['carbs'] as num).toInt(),
      );
}

class FoodProduct {
  final String barcode; // may be synthetic like 'local_chicken'
  final String name;
  final double kcal100;
  final double protein100;
  final double fat100;
  final double carbs100;
  final String source; // 'local' | 'openfoodfacts' | 'custom'

  const FoodProduct({
    required this.barcode,
    required this.name,
    required this.kcal100,
    required this.protein100,
    required this.fat100,
    required this.carbs100,
    this.source = 'local',
  });

  Map<String, dynamic> toMap() => {
        'barcode': barcode,
        'product_name': name,
        'kcal_100': kcal100,
        'protein_100': protein100,
        'fat_100': fat100,
        'carbs_100': carbs100,
        'source': source,
      };

  factory FoodProduct.fromMap(Map<String, dynamic> map) => FoodProduct(
        barcode: map['barcode'] as String,
        name: map['product_name'] as String,
        kcal100: (map['kcal_100'] as num).toDouble(),
        protein100: (map['protein_100'] as num).toDouble(),
        fat100: (map['fat_100'] as num).toDouble(),
        carbs100: (map['carbs_100'] as num).toDouble(),
        source: (map['source'] as String?) ?? 'local',
      );
}

class FoodLogEntry {
  final int? id;
  final String date;
  final String mealType; // 'Завтрак' | 'Обед' | 'Ужин' | 'Перекус'
  final String productName;
  final String barcode;
  final double grams;
  final double kcal100;
  final double protein100;
  final double fat100;
  final double carbs100;

  FoodLogEntry({
    this.id,
    required this.date,
    required this.mealType,
    required this.productName,
    this.barcode = '',
    required this.grams,
    required this.kcal100,
    required this.protein100,
    required this.fat100,
    required this.carbs100,
  });

  double get calories => kcal100 * grams / 100.0;
  double get protein => protein100 * grams / 100.0;
  double get fat => fat100 * grams / 100.0;
  double get carbs => carbs100 * grams / 100.0;

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'date': date,
        'meal_type': mealType,
        'product_name': productName,
        'barcode': barcode,
        'grams': grams,
        'kcal_100': kcal100,
        'protein_100': protein100,
        'fat_100': fat100,
        'carbs_100': carbs100,
      };

  factory FoodLogEntry.fromMap(Map<String, dynamic> map) => FoodLogEntry(
        id: map['id'] as int?,
        date: map['date'] as String,
        mealType: (map['meal_type'] as String?) ?? 'Завтрак',
        productName: map['product_name'] as String,
        barcode: (map['barcode'] as String?) ?? '',
        grams: (map['grams'] as num).toDouble(),
        kcal100: (map['kcal_100'] as num).toDouble(),
        protein100: (map['protein_100'] as num).toDouble(),
        fat100: (map['fat_100'] as num).toDouble(),
        carbs100: (map['carbs_100'] as num).toDouble(),
      );
}

class FocusGoal {
  final int? id;
  final int year;
  final String branch;
  final String title;
  final bool isDone;

  FocusGoal({
    this.id,
    required this.year,
    required this.branch,
    required this.title,
    this.isDone = false,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'year': year,
        'branch': branch,
        'title': title,
        'is_done': isDone ? 1 : 0,
      };

  factory FocusGoal.fromMap(Map<String, dynamic> map) => FocusGoal(
        id: map['id'] as int?,
        year: (map['year'] as num).toInt(),
        branch: map['branch'] as String,
        title: map['title'] as String,
        isDone: ((map['is_done'] as num?)?.toInt() ?? 0) == 1,
      );
}
