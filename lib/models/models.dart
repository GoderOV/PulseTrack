import 'package:flutter/material.dart';

enum SleepLevel {
  red('red', 'Красный', 'Менее 6 часов (< 6 ч)', 5.2, Color(0xFFEF4444)),
  yellow('yellow', 'Жёлтый', '6 – 7 часов', 6.5, Color(0xFFFACC15)),
  lime('lime', 'Салатовый', '7 – 8 часов', 7.5, Color(0xFF84CC16)),
  green('green', 'Самый зелёный', '8 часов и более (8+ ч)', 8.3, Color(0xFF16A34A));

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
        sets: map['sets'] as int,
        reps: map['reps'] as int,
        weightKg: (map['weight_kg'] as num).toDouble(),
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

  CalendarTask({
    this.id,
    required this.date,
    required this.title,
    this.isDone = false,
    this.note = '',
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'date': date,
        'title': title,
        'is_done': isDone ? 1 : 0,
        'note': note,
      };

  factory CalendarTask.fromMap(Map<String, dynamic> map) => CalendarTask(
        id: map['id'] as int?,
        date: map['date'] as String,
        title: map['title'] as String,
        isDone: (map['is_done'] as int) == 1,
        note: (map['note'] as String?) ?? '',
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
        calories: map['calories'] as int,
        protein: map['protein'] as int,
        fat: map['fat'] as int,
        carbs: map['carbs'] as int,
      );
}
