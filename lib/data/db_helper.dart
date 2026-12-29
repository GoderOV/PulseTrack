import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/models.dart';

class DbHelper {
  static final DbHelper instance = DbHelper._();
  DbHelper._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final dbPath = p.join(dir.path, 'pulsetrack.db');

    return openDatabase(
      dbPath,
      version: 3,
      onCreate: (db, version) async {
        await _createV1Tables(db);
        await _createV2Tables(db);
        await _createV3Tables(db);
        await _seedInitialData(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2Tables(db);
          await _safeAddColumn(db, 'calendar_tasks', "start_time TEXT NOT NULL DEFAULT ''");
          await _safeAddColumn(db, 'calendar_tasks', "end_time TEXT NOT NULL DEFAULT ''");
          await _safeAddColumn(db, 'calendar_tasks', "event_type TEXT NOT NULL DEFAULT 'task'");
          await _safeAddColumn(db, 'calendar_tasks', 'color_value INTEGER NOT NULL DEFAULT 0xFFA8322B');
          await _seedV2DefaultsIfEmpty(db);
        }
        if (oldVersion < 3) {
          await _createV3Tables(db);
          await _safeAddColumn(db, 'calendar_tasks', 'priority INTEGER NOT NULL DEFAULT 2');
          await _safeAddColumn(db, 'calendar_tasks', "recurrence TEXT NOT NULL DEFAULT 'none'");
          await _safeAddColumn(db, 'calendar_tasks', "label TEXT NOT NULL DEFAULT ''");
        }
      },
    );
  }

  Future<void> _safeAddColumn(Database db, String table, String columnDef) async {
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $columnDef');
    } catch (_) {
      // Column already exists
    }
  }

  Future<void> _createV1Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS habits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS habit_logs (
        date TEXT NOT NULL,
        habit_id INTEGER NOT NULL,
        PRIMARY KEY (date, habit_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sleep_logs (
        date TEXT PRIMARY KEY,
        level TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS water_logs (
        date TEXT PRIMARY KEY,
        amount_ml INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS nutrition_logs (
        date TEXT PRIMARY KEY,
        calories INTEGER NOT NULL,
        protein INTEGER NOT NULL,
        fat INTEGER NOT NULL,
        carbs INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS workouts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        exercise TEXT NOT NULL,
        sets INTEGER NOT NULL,
        reps INTEGER NOT NULL,
        weight_kg REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS body_metrics (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        metric_name TEXT NOT NULL,
        value REAL NOT NULL,
        unit TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS calendar_tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        title TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0,
        note TEXT NOT NULL DEFAULT '',
        start_time TEXT NOT NULL DEFAULT '',
        end_time TEXT NOT NULL DEFAULT '',
        event_type TEXT NOT NULL DEFAULT 'task',
        color_value INTEGER NOT NULL DEFAULT 0xFFA8322B,
        priority INTEGER NOT NULL DEFAULT 2,
        recurrence TEXT NOT NULL DEFAULT 'none',
        label TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        muscle_group TEXT NOT NULL DEFAULT 'Грудь',
        default_sets INTEGER NOT NULL DEFAULT 3,
        default_reps INTEGER NOT NULL DEFAULT 12
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS workout_programs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        goal TEXT NOT NULL DEFAULT 'Сила и форма',
        days_per_week INTEGER NOT NULL DEFAULT 3,
        plan_json TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS food_cache (
        barcode TEXT PRIMARY KEY,
        product_name TEXT NOT NULL,
        kcal_100 REAL NOT NULL,
        protein_100 REAL NOT NULL,
        fat_100 REAL NOT NULL,
        carbs_100 REAL NOT NULL,
        source TEXT NOT NULL DEFAULT 'local'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS food_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        meal_type TEXT NOT NULL DEFAULT 'Завтрак',
        product_name TEXT NOT NULL,
        barcode TEXT NOT NULL DEFAULT '',
        grams REAL NOT NULL,
        kcal_100 REAL NOT NULL,
        protein_100 REAL NOT NULL,
        fat_100 REAL NOT NULL,
        carbs_100 REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS focus_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        year INTEGER NOT NULL,
        branch TEXT NOT NULL,
        title TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS steps_logs (
        date TEXT PRIMARY KEY,
        steps INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS habit_categories (
        name TEXT PRIMARY KEY
      )
    ''');
    for (final cat in ['Здоровье', 'Питание', 'Вода', 'Спорт', 'Режим', 'Рост']) {
      await db.insert('habit_categories', {'name': cat}, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _seedInitialData(Database db) async {
    final starterHabits = [
      {'name': 'Выпить дневную норму воды', 'category': 'Вода'},
      {'name': 'Осознанное питание', 'category': 'Питание'},
      {'name': 'Физическая активность', 'category': 'Спорт'},
      {'name': 'Лечь спать вовремя', 'category': 'Режим'},
      {'name': '10 000 шагов', 'category': 'Здоровье'},
    ];
    for (final h in starterHabits) {
      await db.insert('habits', h);
    }
    await _seedV2DefaultsIfEmpty(db);
  }

  Future<void> _seedV2DefaultsIfEmpty(Database db) async {
    final exCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM custom_exercises')) ?? 0;
    if (exCount == 0) {
      final starters = [
        {'name': 'Отжимания', 'muscle_group': 'Грудь', 'default_sets': 4, 'default_reps': 20},
        {'name': 'Подтягивания', 'muscle_group': 'Спина / Руки', 'default_sets': 4, 'default_reps': 10},
        {'name': 'Жим лёжа', 'muscle_group': 'Грудь', 'default_sets': 4, 'default_reps': 8},
        {'name': 'Приседания', 'muscle_group': 'Ноги', 'default_sets': 4, 'default_reps': 10},
        {'name': 'Становая тяга', 'muscle_group': 'Спина / Руки', 'default_sets': 3, 'default_reps': 6},
        {'name': 'Брусья', 'muscle_group': 'Грудь', 'default_sets': 3, 'default_reps': 12},
        {'name': 'Тяга гантели', 'muscle_group': 'Спина / Руки', 'default_sets': 3, 'default_reps': 12},
        {'name': 'Пресс (скручивания)', 'muscle_group': 'Кор', 'default_sets': 3, 'default_reps': 20},
        {'name': 'Планка (сек)', 'muscle_group': 'Кор', 'default_sets': 3, 'default_reps': 60},
        {'name': 'Бег (км)', 'muscle_group': 'Ноги', 'default_sets': 1, 'default_reps': 5},
      ];
      for (final e in starters) {
        await db.insert('custom_exercises', e, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }

    final progCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM workout_programs')) ?? 0;
    if (progCount == 0) {
      final fullBody = [
        const ProgramDay(title: 'День А — База', exercises: [
          ProgramExercise(name: 'Приседания', sets: 4, repsRange: '8–10', rest: '120 сек'),
          ProgramExercise(name: 'Жим лёжа', sets: 4, repsRange: '8–10', rest: '120 сек'),
          ProgramExercise(name: 'Подтягивания', sets: 3, repsRange: '8–12', rest: '90 сек'),
          ProgramExercise(name: 'Планка (сек)', sets: 3, repsRange: '60 сек', rest: '60 сек'),
        ]),
        const ProgramDay(title: 'День Б — Сила и кор', exercises: [
          ProgramExercise(name: 'Становая тяга', sets: 3, repsRange: '5–6', rest: '150 сек'),
          ProgramExercise(name: 'Брусья', sets: 3, repsRange: '10–12', rest: '90 сек'),
          ProgramExercise(name: 'Тяга гантели', sets: 3, repsRange: '10–12', rest: '90 сек'),
          ProgramExercise(name: 'Пресс (скручивания)', sets: 3, repsRange: '15–20', rest: '60 сек'),
        ]),
        const ProgramDay(title: 'День В — Выносливость', exercises: [
          ProgramExercise(name: 'Отжимания', sets: 4, repsRange: '15–25', rest: '60 сек'),
          ProgramExercise(name: 'Приседания', sets: 3, repsRange: '15–20', rest: '75 сек'),
          ProgramExercise(name: 'Подтягивания', sets: 3, repsRange: '6–10', rest: '90 сек'),
          ProgramExercise(name: 'Бег (км)', sets: 1, repsRange: '3–5 км', rest: '—'),
        ]),
      ];
      await db.insert('workout_programs', {
        'name': 'Full Body 3×/неделю',
        'goal': 'Общая сила и форма',
        'days_per_week': 3,
        'plan_json': jsonEncode(fullBody.map((d) => d.toJson()).toList()),
      });

      final upperLower = [
        const ProgramDay(title: 'Верх тела (Сила)', exercises: [
          ProgramExercise(name: 'Жим лёжа', sets: 4, repsRange: '6–8', rest: '120 сек'),
          ProgramExercise(name: 'Подтягивания', sets: 4, repsRange: '8–10', rest: '90 сек'),
          ProgramExercise(name: 'Брусья', sets: 3, repsRange: '10–12', rest: '90 сек'),
          ProgramExercise(name: 'Тяга гантели', sets: 3, repsRange: '10–12', rest: '75 сек'),
        ]),
        const ProgramDay(title: 'Низ тела + Кор', exercises: [
          ProgramExercise(name: 'Приседания', sets: 4, repsRange: '8–10', rest: '120 сек'),
          ProgramExercise(name: 'Становая тяга', sets: 3, repsRange: '6–8', rest: '150 сек'),
          ProgramExercise(name: 'Пресс (скручивания)', sets: 3, repsRange: '20', rest: '60 сек'),
          ProgramExercise(name: 'Планка (сек)', sets: 3, repsRange: '60 сек', rest: '60 сек'),
        ]),
      ];
      await db.insert('workout_programs', {
        'name': 'Верх / Низ (Upper-Lower)',
        'goal': 'Мышечный рост и прогрессия',
        'days_per_week': 4,
        'plan_json': jsonEncode(upperLower.map((d) => d.toJson()).toList()),
      });
    }

    final goalCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM focus_goals')) ?? 0;
    if (goalCount == 0) {
      final y = DateTime.now().year;
      final genericGoals = [
        {'year': y, 'branch': 'Здоровье и спорт', 'title': 'Регулярные тренировки 3–4×/нед', 'is_done': 0},
        {'year': y, 'branch': 'Здоровье и спорт', 'title': 'Держать целевой вес и форму', 'is_done': 0},
        {'year': y, 'branch': 'Режим и энергия', 'title': 'Сон 7.5–8.5 часов стабильно', 'is_done': 0},
        {'year': y, 'branch': 'Режим и энергия', 'title': 'Соблюдать водный баланс каждый день', 'is_done': 0},
        {'year': y, 'branch': 'Обучение и навыки', 'title': 'Ежедневная практика ключевого навыка', 'is_done': 0},
        {'year': y, 'branch': 'Обучение и навыки', 'title': 'Прочитать 12 книг за год', 'is_done': 0},
        {'year': y, 'branch': 'Проекты и рост', 'title': 'Довести личный проект до результата', 'is_done': 0},
      ];
      for (final g in genericGoals) {
        await db.insert('focus_goals', g);
      }
    }
  }

  // ==================== HABITS ====================
  Future<List<Habit>> getHabits() async {
    final db = await database;
    final rows = await db.query('habits', orderBy: 'id ASC');
    return rows.map(Habit.fromMap).toList();
  }

  Future<int> addHabit(Habit habit) async {
    final db = await database;
    return db.insert('habits', habit.toMap());
  }

  Future<void> deleteHabit(int id) async {
    final db = await database;
    await db.delete('habit_logs', where: 'habit_id = ?', whereArgs: [id]);
    await db.delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<String, Set<int>>> getHabitLogsForMonth(int year, int month) async {
    final db = await database;
    final prefix = '$year-${month.toString().padLeft(2, '0')}-';
    final rows = await db.query('habit_logs', where: 'date LIKE ?', whereArgs: ['$prefix%']);
    final map = <String, Set<int>>{};
    for (final r in rows) {
      final d = r['date'] as String;
      final hid = r['habit_id'] as int;
      map.putIfAbsent(d, () => <int>{}).add(hid);
    }
    return map;
  }

  Future<Map<int, Set<String>>> getHabitLogsByHabitForYear(int year) async {
    final db = await database;
    final rows = await db.query('habit_logs', where: 'date LIKE ?', whereArgs: ['$year-%']);
    final map = <int, Set<String>>{};
    for (final r in rows) {
      final d = r['date'] as String;
      final hid = r['habit_id'] as int;
      map.putIfAbsent(hid, () => <String>{}).add(d);
    }
    return map;
  }

  Future<void> toggleHabitLog(String date, int habitId, bool checked) async {
    final db = await database;
    if (checked) {
      await db.insert('habit_logs', {'date': date, 'habit_id': habitId}, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db.delete('habit_logs', where: 'date = ? AND habit_id = ?', whereArgs: [date, habitId]);
    }
  }

  // ==================== SLEEP ====================
  Future<Map<String, SleepLevel>> getSleepForYear(int year) async {
    final db = await database;
    final rows = await db.query('sleep_logs', where: 'date LIKE ?', whereArgs: ['$year-%']);
    final map = <String, SleepLevel>{};
    for (final r in rows) {
      final lvl = SleepLevel.fromKey(r['level'] as String?);
      if (lvl != null) map[r['date'] as String] = lvl;
    }
    return map;
  }

  Future<void> setSleepDay(String date, SleepLevel? level) async {
    final db = await database;
    if (level == null) {
      await db.delete('sleep_logs', where: 'date = ?', whereArgs: [date]);
    } else {
      await db.insert('sleep_logs', {'date': date, 'level': level.key}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ==================== WATER ====================
  Future<int> getWaterForDate(String date) async {
    final db = await database;
    final rows = await db.query('water_logs', where: 'date = ?', whereArgs: [date]);
    if (rows.isEmpty) return 0;
    return (rows.first['amount_ml'] as num).toInt();
  }

  Future<Map<String, int>> getWaterForMonth(int year, int month) async {
    final db = await database;
    final prefix = '$year-${month.toString().padLeft(2, '0')}-';
    final rows = await db.query('water_logs', where: 'date LIKE ?', whereArgs: ['$prefix%']);
    return {for (final r in rows) r['date'] as String: (r['amount_ml'] as num).toInt()};
  }

  Future<void> setWaterForDate(String date, int amountMl) async {
    final db = await database;
    await db.insert('water_logs', {'date': date, 'amount_ml': amountMl.clamp(0, 15000)}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ==================== NUTRITION & FOOD DIARY ====================
  Future<NutritionLog?> getNutritionForDate(String date) async {
    final db = await database;
    final rows = await db.query('nutrition_logs', where: 'date = ?', whereArgs: [date]);
    if (rows.isEmpty) return null;
    return NutritionLog.fromMap(rows.first);
  }

  Future<void> upsertNutrition(NutritionLog log) async {
    final db = await database;
    await db.insert('nutrition_logs', log.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<FoodLogEntry>> getFoodLogsForDate(String date) async {
    final db = await database;
    final rows = await db.query('food_logs', where: 'date = ?', whereArgs: [date], orderBy: 'id ASC');
    return rows.map(FoodLogEntry.fromMap).toList();
  }

  Future<Set<String>> getFoodLogDatesForMonth(int year, int month) async {
    final db = await database;
    final prefix = '$year-${month.toString().padLeft(2, '0')}-';
    final rows = await db.rawQuery('SELECT DISTINCT date FROM food_logs WHERE date LIKE ?', ['$prefix%']);
    return rows.map((r) => r['date'] as String).toSet();
  }

  Future<int> addFoodLog(FoodLogEntry entry) async {
    final db = await database;
    final id = await db.insert('food_logs', entry.toMap());
    await syncNutritionSummaryFromFoodLogs(entry.date);
    return id;
  }

  Future<void> deleteFoodLog(int id, String date) async {
    final db = await database;
    await db.delete('food_logs', where: 'id = ?', whereArgs: [id]);
    await syncNutritionSummaryFromFoodLogs(date);
  }

  Future<void> syncNutritionSummaryFromFoodLogs(String date) async {
    final entries = await getFoodLogsForDate(date);
    if (entries.isEmpty) return;
    double kcal = 0, prot = 0, fat = 0, carb = 0;
    for (final e in entries) {
      kcal += e.calories;
      prot += e.protein;
      fat += e.fat;
      carb += e.carbs;
    }
    await upsertNutrition(NutritionLog(
      date: date,
      calories: kcal.round(),
      protein: prot.round(),
      fat: fat.round(),
      carbs: carb.round(),
    ));
  }

  Future<void> cacheFoodProduct(FoodProduct product) async {
    final db = await database;
    await db.insert('food_cache', product.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<FoodProduct?> getCachedFoodByBarcode(String barcode) async {
    final db = await database;
    final rows = await db.query('food_cache', where: 'barcode = ?', whereArgs: [barcode]);
    if (rows.isEmpty) return null;
    return FoodProduct.fromMap(rows.first);
  }

  Future<List<FoodProduct>> searchCachedFoods(String query) async {
    final db = await database;
    if (query.trim().isEmpty) {
      final rows = await db.query('food_cache', orderBy: 'product_name ASC', limit: 30);
      return rows.map(FoodProduct.fromMap).toList();
    }
    final rows = await db.query(
      'food_cache',
      where: 'product_name LIKE ? OR barcode LIKE ?',
      whereArgs: ['%${query.trim()}%', '%${query.trim()}%'],
      limit: 30,
    );
    return rows.map(FoodProduct.fromMap).toList();
  }

  // ==================== WORKOUTS, EXERCISES & PROGRAMS ====================
  Future<List<WorkoutEntry>> getWorkouts({int? year}) async {
    final db = await database;
    final rows = year != null
        ? await db.query('workouts', where: 'date LIKE ?', whereArgs: ['$year-%'], orderBy: 'date DESC, id DESC')
        : await db.query('workouts', orderBy: 'date DESC, id DESC');
    return rows.map(WorkoutEntry.fromMap).toList();
  }

  Future<int> addWorkout(WorkoutEntry entry) async {
    final db = await database;
    return db.insert('workouts', entry.toMap());
  }

  Future<void> deleteWorkout(int id) async {
    final db = await database;
    await db.delete('workouts', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<CustomExercise>> getCustomExercises() async {
    final db = await database;
    final rows = await db.query('custom_exercises', orderBy: 'name ASC');
    return rows.map(CustomExercise.fromMap).toList();
  }

  Future<int> upsertCustomExercise(CustomExercise ex) async {
    final db = await database;
    return db.insert('custom_exercises', ex.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCustomExercise(int id) async {
    final db = await database;
    await db.delete('custom_exercises', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<WorkoutProgram>> getWorkoutPrograms() async {
    final db = await database;
    final rows = await db.query('workout_programs', orderBy: 'id ASC');
    return rows.map(WorkoutProgram.fromMap).toList();
  }

  Future<int> addWorkoutProgram(WorkoutProgram prog) async {
    final db = await database;
    return db.insert('workout_programs', prog.toMap());
  }

  Future<void> deleteWorkoutProgram(int id) async {
    final db = await database;
    await db.delete('workout_programs', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== BODY METRICS ====================
  Future<List<BodyMetricEntry>> getBodyMetrics({String? metricName}) async {
    final db = await database;
    final rows = metricName != null
        ? await db.query('body_metrics', where: 'metric_name = ?', whereArgs: [metricName], orderBy: 'date ASC, id ASC')
        : await db.query('body_metrics', orderBy: 'date DESC, id DESC');
    return rows.map(BodyMetricEntry.fromMap).toList();
  }

  Future<int> addBodyMetric(BodyMetricEntry entry) async {
    final db = await database;
    return db.insert('body_metrics', entry.toMap());
  }

  Future<void> deleteBodyMetric(int id) async {
    final db = await database;
    await db.delete('body_metrics', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== CALENDAR ====================
  Future<List<CalendarTask>> getTasksForDate(String date) async {
    final db = await database;
    final rows = await db.query('calendar_tasks', where: 'date = ?', whereArgs: [date], orderBy: 'start_time ASC, id ASC');
    return rows.map(CalendarTask.fromMap).toList();
  }

  Future<Map<String, List<CalendarTask>>> getTasksForMonthMap(int year, int month) async {
    final db = await database;
    final prefix = '$year-${month.toString().padLeft(2, '0')}-';
    final rows = await db.query('calendar_tasks', where: 'date LIKE ?', whereArgs: ['$prefix%'], orderBy: 'start_time ASC, id ASC');
    final map = <String, List<CalendarTask>>{};
    for (final r in rows) {
      final t = CalendarTask.fromMap(r);
      map.putIfAbsent(t.date, () => []).add(t);
    }
    return map;
  }

  Future<Set<String>> getTaskDatesForMonth(int year, int month) async {
    final db = await database;
    final prefix = '$year-${month.toString().padLeft(2, '0')}-';
    final rows = await db.rawQuery('SELECT DISTINCT date FROM calendar_tasks WHERE date LIKE ?', ['$prefix%']);
    return rows.map((r) => r['date'] as String).toSet();
  }

  Future<int> addCalendarTask(CalendarTask task) async {
    final db = await database;
    return db.insert('calendar_tasks', task.toMap());
  }

  Future<void> toggleCalendarTask(int id, bool isDone) async {
    final db = await database;
    await db.update('calendar_tasks', {'is_done': isDone ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteCalendarTask(int id) async {
    final db = await database;
    await db.delete('calendar_tasks', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== FOCUS MIND MAP GOALS ====================
  Future<List<FocusGoal>> getFocusGoals(int year) async {
    final db = await database;
    final rows = await db.query('focus_goals', where: 'year = ?', whereArgs: [year], orderBy: 'branch ASC, id ASC');
    return rows.map(FocusGoal.fromMap).toList();
  }

  Future<int> addFocusGoal(FocusGoal goal) async {
    final db = await database;
    return db.insert('focus_goals', goal.toMap());
  }

  Future<void> toggleFocusGoal(int id, bool isDone) async {
    final db = await database;
    await db.update('focus_goals', {'is_done': isDone ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteFocusGoal(int id) async {
    final db = await database;
    await db.delete('focus_goals', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== HABIT CATEGORIES & STEPS ====================
  Future<List<String>> getHabitCategories() async {
    final db = await database;
    final rows = await db.query('habit_categories', orderBy: 'name ASC');
    if (rows.isEmpty) {
      return ['Здоровье', 'Питание', 'Вода', 'Спорт', 'Режим', 'Рост'];
    }
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<void> addHabitCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final db = await database;
    await db.insert('habit_categories', {'name': trimmed}, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> deleteHabitCategory(String name) async {
    final db = await database;
    await db.delete('habit_categories', where: 'name = ?', whereArgs: [name]);
  }

  Future<int> getStepsForDate(String date) async {
    final db = await database;
    final rows = await db.query('steps_logs', where: 'date = ?', whereArgs: [date]);
    if (rows.isEmpty) return 0;
    return (rows.first['steps'] as num).toInt();
  }

  Future<void> setStepsForDate(String date, int steps) async {
    final db = await database;
    await db.insert('steps_logs', {'date': date, 'steps': steps.clamp(0, 100000)}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ==================== BACKUP / RESTORE / CLEAR ====================
  static const _allTables = [
    'habits',
    'habit_logs',
    'habit_categories',
    'sleep_logs',
    'water_logs',
    'steps_logs',
    'nutrition_logs',
    'workouts',
    'body_metrics',
    'calendar_tasks',
    'custom_exercises',
    'workout_programs',
    'food_cache',
    'food_logs',
    'focus_goals',
  ];

  Future<String> exportAllToJson() async {
    final db = await database;
    final dump = <String, dynamic>{'version': 3, 'exported_at': DateTime.now().toIso8601String()};
    for (final t in _allTables) {
      dump[t] = await db.query(t);
    }
    return const JsonEncoder.withIndent('  ').convert(dump);
  }

  Future<void> importAllFromJson(String jsonStr) async {
    final data = jsonDecode(jsonStr) as Map<String, dynamic>;
    final db = await database;
    await db.transaction((txn) async {
      for (final t in _allTables) {
        await txn.delete(t);
      }
      for (final t in _allTables) {
        final rows = data[t];
        if (rows is List) {
          for (final row in rows) {
            if (row is Map<String, dynamic>) {
              await txn.insert(t, row, conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
      }
    });
    await _seedV2DefaultsIfEmpty(db);
  }

  Future<void> clearAllUserData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in _allTables) {
        await txn.delete(t);
      }
    });
    await _seedV2DefaultsIfEmpty(db);
  }
}
