import 'dart:io';
import 'package:path/path.dart' as p;
import '../data/db_helper.dart';
import '../models/models.dart';

class OfflineIntegrations {
  static final _db = DbHelper.instance;

  /// Exports a daily summary Markdown file directly into an Obsidian Vault folder.
  static Future<String> exportTodayToObsidian(String vaultFolderPath, {DateTime? date}) async {
    final target = date ?? DateTime.now();
    final dateKey = '${target.year}-${target.month.toString().padLeft(2, '0')}-${target.day.toString().padLeft(2, '0')}';

    final habits = await _db.getHabits();
    final habitLogs = await _db.getHabitLogsForMonth(target.year, target.month);
    final doneIds = habitLogs[dateKey] ?? <int>{};
    final sleepYear = await _db.getSleepForYear(target.year);
    final sleep = sleepYear[dateKey];
    final waterMl = await _db.getWaterForDate(dateKey);
    final nutrition = await _db.getNutritionForDate(dateKey);
    final workouts = (await _db.getWorkouts(year: target.year)).where((w) => w.date == dateKey).toList();
    final tasks = await _db.getTasksForDate(dateKey);
    final metrics = (await _db.getBodyMetrics()).where((m) => m.date == dateKey).toList();

    final buf = StringBuffer()
      ..writeln('---')
      ..writeln('date: $dateKey')
      ..writeln('tags: [pulsetrack, daily, tracker]')
      ..writeln('---')
      ..writeln()
      ..writeln('# PulseTrack — $dateKey')
      ..writeln()
      ..writeln('## Основное')
      ..writeln('- **Сон:** ${sleep?.subtitle ?? 'не отмечено'}')
      ..writeln('- **Вода:** $waterMl мл');

    if (nutrition != null) {
      buf.writeln('- **Питание:** ${nutrition.calories} ккал (Б: ${nutrition.protein}г / Ж: ${nutrition.fat}г / У: ${nutrition.carbs}г)');
    }

    buf
      ..writeln()
      ..writeln('## Привычки');
    if (habits.isEmpty) {
      buf.writeln('- _Привычки не добавлены_');
    } else {
      for (final h in habits) {
        final mark = doneIds.contains(h.id) ? 'x' : ' ';
        buf.writeln('- [$mark] ${h.name} _(${h.category})_');
      }
    }

    buf
      ..writeln()
      ..writeln('## Задачи и события');
    if (tasks.isEmpty) {
      buf.writeln('- _Задач нет_');
    } else {
      for (final t in tasks) {
        final mark = t.isDone ? 'x' : ' ';
        final timePrefix = t.startTime.isNotEmpty ? '**${t.startTime}** ' : '';
        buf.writeln('- [$mark] $timePrefix${t.title}');
      }
    }

    if (workouts.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('## Тренировки');
      for (final w in workouts) {
        final wt = w.weightKg > 0 ? ' (${w.weightKg} кг)' : '';
        buf.writeln('- **${w.exercise}:** ${w.sets}×${w.reps}$wt — итого ${w.totalReps} повт.');
      }
    }

    if (metrics.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('## Параметры тела');
      for (final m in metrics) {
        buf.writeln('- **${m.metricName}:** ${m.value} ${m.unit}');
      }
    }

    final filePath = p.join(vaultFolderPath, '$dateKey.md');
    await File(filePath).writeAsString(buf.toString());
    return filePath;
  }

  /// Exports calendar tasks/events to RFC 5545 .ics (supports timed events & Google Calendar).
  static Future<String> exportCalendarToIcs() async {
    final now = DateTime.now();
    final db = await _db.database;
    final rows = await db.query('calendar_tasks', orderBy: 'date ASC, start_time ASC, id ASC');

    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//PulseTrack//Offline Calendar//RU')
      ..writeln('CALSCALE:GREGORIAN');

    final stamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}T000000Z';

    for (final r in rows) {
      final dateRaw = (r['date'] as String).replaceAll('-', '');
      final title = (r['title'] as String).replaceAll('\n', ' ').replaceAll(',', r'\,');
      final startTime = ((r['start_time'] as String?) ?? '').replaceAll(':', '');
      final endTime = ((r['end_time'] as String?) ?? '').replaceAll(':', '');
      final id = r['id'];
      buf
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:pulsetrack-$id@local')
        ..writeln('DTSTAMP:$stamp');
      if (startTime.length >= 4) {
        buf.writeln('DTSTART:${dateRaw}T${startTime.padRight(6, '0')}');
        if (endTime.length >= 4) {
          buf.writeln('DTEND:${dateRaw}T${endTime.padRight(6, '0')}');
        }
      } else {
        buf.writeln('DTSTART;VALUE=DATE:$dateRaw');
      }
      buf
        ..writeln('SUMMARY:$title')
        ..writeln('END:VEVENT');
    }

    buf.writeln('END:VCALENDAR');
    return buf.toString();
  }

  /// Imports VEVENT entries (SUMMARY + DTSTART/DTEND) from a .ics file.
  static Future<int> importCalendarFromIcs(String icsContent) async {
    final lines = icsContent.split(RegExp(r'\r?\n'));
    String? curDate;
    String curStart = '';
    String curEnd = '';
    String? curSummary;
    int imported = 0;

    for (final raw in lines) {
      final line = raw.trim();
      if (line == 'BEGIN:VEVENT') {
        curDate = null;
        curStart = '';
        curEnd = '';
        curSummary = null;
      } else if (line.startsWith('DTSTART')) {
        final colonIdx = line.indexOf(':');
        if (colonIdx != -1) {
          final val = line.substring(colonIdx + 1).trim();
          if (val.length >= 8) {
            curDate = '${val.substring(0, 4)}-${val.substring(4, 6)}-${val.substring(6, 8)}';
          }
          if (val.length >= 13 && val.contains('T')) {
            final tPart = val.split('T')[1];
            if (tPart.length >= 4) curStart = '${tPart.substring(0, 2)}:${tPart.substring(2, 4)}';
          }
        }
      } else if (line.startsWith('DTEND')) {
        final colonIdx = line.indexOf(':');
        if (colonIdx != -1) {
          final val = line.substring(colonIdx + 1).trim();
          if (val.length >= 13 && val.contains('T')) {
            final tPart = val.split('T')[1];
            if (tPart.length >= 4) curEnd = '${tPart.substring(0, 2)}:${tPart.substring(2, 4)}';
          }
        }
      } else if (line.startsWith('SUMMARY:')) {
        curSummary = line.substring('SUMMARY:'.length).replaceAll(r'\,', ',').trim();
      } else if (line == 'END:VEVENT') {
        if (curDate != null && curSummary != null && curSummary.isNotEmpty) {
          await _db.addCalendarTask(CalendarTask(
            date: curDate,
            title: curSummary,
            startTime: curStart,
            endTime: curEnd,
            eventType: curStart.isNotEmpty ? 'event' : 'task',
            colorValue: curStart.isNotEmpty ? 0xFF3D5A80 : 0xFFA8322B,
          ));
          imported++;
        }
      }
    }
    return imported;
  }
}
