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
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE habits (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            category TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE habit_logs (
            date TEXT NOT NULL,
            habit_id INTEGER NOT NULL,
            PRIMARY KEY (date, habit_id)
          )
        ''');

        await db.execute('''
          CREATE TABLE sleep_logs (
            date TEXT PRIMARY KEY,
            level TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE water_logs (
            date TEXT PRIMARY KEY,
            amount_ml INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE nutrition_logs (
            date TEXT PRIMARY KEY,
            calories INTEGER NOT NULL,
            protein INTEGER NOT NULL,
            fat INTEGER NOT NULL,
            carbs INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE workouts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT NOT NULL,
            exercise TEXT NOT NULL,
            sets INTEGER NOT NULL,
            reps INTEGER NOT NULL,
            weight_kg REAL NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE body_metrics (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT NOT NULL,
            metric_name TEXT NOT NULL,
            value REAL NOT NULL,
            unit TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE calendar_tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT NOT NULL,
            title TEXT NOT NULL,
            is_done INTEGER NOT NULL DEFAULT 0,
            note TEXT NOT NULL DEFAULT ''
          )
        ''');

        final starterHabits = [
          {'name': 'Выпить 2.5 л воды', 'category': 'Вода'},
          {'name': 'Чистое питание (без сахара)', 'category': 'Питание'},
          {'name': 'Силовая / Отжимания', 'category': 'Спорт'},
          {'name': 'Лечь спать до 23:30', 'category': 'Режим'},
          {'name': '10 000 шагов', 'category': 'Здоровье'},
        ];
        for (final h in starterHabits) {
          await db.insert('habits', h);
        }
      },
    );
  }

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

  Future<void> toggleHabitLog(String date, int habitId, bool checked) async {
    final db = await database;
    if (checked) {
      await db.insert(
        'habit_logs',
        {'date': date, 'habit_id': habitId},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await db.delete('habit_logs', where: 'date = ? AND habit_id = ?', whereArgs: [date, habitId]);
    }
  }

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

  Future<int> getWaterForDate(String date) async {
    final db = await database;
    final rows = await db.query('water_logs', where: 'date = ?', whereArgs: [date]);
    if (rows.isEmpty) return 0;
    return rows.first['amount_ml'] as int;
  }

  Future<void> setWaterForDate(String date, int amountMl) async {
    final db = await database;
    await db.insert(
      'water_logs',
      {'date': date, 'amount_ml': amountMl.clamp(0, 15000)},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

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

  Future<List<CalendarTask>> getTasksForDate(String date) async {
    final db = await database;
    final rows = await db.query('calendar_tasks', where: 'date = ?', whereArgs: [date], orderBy: 'id ASC');
    return rows.map(CalendarTask.fromMap).toList();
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

  Future<String> exportAllToJson() async {
    final db = await database;
    final tables = [
      'habits',
      'habit_logs',
      'sleep_logs',
      'water_logs',
      'nutrition_logs',
      'workouts',
      'body_metrics',
      'calendar_tasks',
    ];
    final dump = <String, dynamic>{'version': 1, 'exported_at': DateTime.now().toIso8601String()};
    for (final t in tables) {
      dump[t] = await db.query(t);
    }
    return const JsonEncoder.withIndent('  ').convert(dump);
  }

  Future<void> importAllFromJson(String jsonStr) async {
    final data = jsonDecode(jsonStr) as Map<String, dynamic>;
    final db = await database;
    await db.transaction((txn) async {
      final tables = [
        'habit_logs',
        'habits',
        'sleep_logs',
        'water_logs',
        'nutrition_logs',
        'workouts',
        'body_metrics',
        'calendar_tasks',
      ];
      for (final t in tables) {
        await txn.delete(t);
      }
      for (final t in tables) {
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
  }
}
