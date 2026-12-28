import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../data/db_helper.dart';
import '../theme/app_theme.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  static const _askedKey = 'notif_permission_asked';
  static const _enabledKey = 'notif_enabled';
  static const _motivationEnabledKey = 'notif_motivation_enabled';

  static const int _eveningReminderId = 1001;
  static const int _motivationId = 1002;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const List<String> _gentleReminders = [
    'Спокойный вечерний чек-ин: загляни отметить привычки, воду и посмотреть задачи в календаре.',
    'Пара минут для себя: проверь, всё ли отмечено за сегодня в трекере и готов ли план на завтра.',
    'Не забудь зафиксировать сегодняшний сон, воду и тренировку — система любит регулярность.',
  ];

  static const List<String> _motivationalQuotes = [
    'Дисциплина — это выбор между тем, что хочется сейчас, и тем, кем ты хочешь стать.',
    'Маленький шаг каждый день сильнее редкого рывка. Сделай свою норму на сегодня.',
    'Фокус и система побеждают хаос. Держи темп.',
    'Никто не видит твоей тихой работы сейчас, но результат скажет всё за тебя.',
    'Сделай сегодня то, за что скажешь себе спасибо через год.',
    'Состояние потока приходит через действие. Закрой следующую задачу.',
  ];

  Future<void> init() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    _setLocalTimezoneByOffset();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const linuxInit = LinuxInitializationSettings(defaultActionName: 'Открыть PulseTrack');

    const initSettings = InitializationSettings(
      android: androidInit,
      linux: linuxInit,
    );

    if (Platform.isAndroid || Platform.isLinux) {
      await _plugin.initialize(initSettings);
    }
    _initialized = true;
  }

  void _setLocalTimezoneByOffset() {
    final offsetHours = DateTime.now().timeZoneOffset.inHours;
    final locations = tz.timeZoneDatabase.locations.values;
    for (final loc in locations) {
      if (loc.currentTimeZone.offset == offsetHours * 3600000) {
        tz.setLocalLocation(loc);
        return;
      }
    }
    tz.setLocalLocation(tz.UTC);
  }

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? false;
  }

  Future<bool> isMotivationEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_motivationEnabledKey) ?? true;
  }

  /// Adaptive permission prompt shown once on first launch.
  Future<void> askOnFirstLaunch(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) {
      if (await isEnabled()) {
        await scheduleAdaptiveNotifications();
      }
      return;
    }

    if (!context.mounted) return;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        title: const Text('Напоминания PulseTrack'),
        content: const Text(
          'Разрешить локальные уведомления?\n\n'
          '• Спокойное вечернее напоминание, если за день ничего не отмечено.\n'
          '• Редкие мотивационные фразы днём для поддержания дисциплины.\n\n'
          'Всё работает офлайн без интернета и спама. Отключить можно в любой момент в меню.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Не сейчас')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Разрешить')),
        ],
      ),
    );

    await prefs.setBool(_askedKey, true);
    if (agreed == true) {
      await setEnabled(true, requestOsPermission: true);
    } else {
      await setEnabled(false, requestOsPermission: false);
    }
  }

  Future<void> setEnabled(bool value, {bool requestOsPermission = true}) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);

    if (!value) {
      if (Platform.isAndroid || Platform.isLinux) {
        await _plugin.cancelAll();
      }
      return;
    }

    if (requestOsPermission && Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
    }

    await scheduleAdaptiveNotifications();
  }

  Future<void> setMotivationEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_motivationEnabledKey, value);
    if (await isEnabled()) {
      await scheduleAdaptiveNotifications();
    }
  }

  Future<void> scheduleAdaptiveNotifications() async {
    await init();
    if (!await isEnabled()) return;

    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    // Check if user already logged water or sleep today to avoid nagging
    final waterToday = await DbHelper.instance.getWaterForDate(todayKey);
    final sleepYear = await DbHelper.instance.getSleepForYear(now.year);
    final loggedToday = waterToday > 0 || sleepYear.containsKey(todayKey);

    final rnd = Random();
    final reminderBody = _gentleReminders[rnd.nextInt(_gentleReminders.length)];
    final motivationBody = _motivationalQuotes[rnd.nextInt(_motivationalQuotes.length)];

    if (Platform.isAndroid) {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'pulsetrack_reminders',
          'Напоминания и дисциплина',
          channelDescription: 'Ненавязчивые напоминания и мотивация',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      );

      // Schedule evening check-in at 21:00 (tomorrow if already logged today or past 21:00)
      var evening = tz.TZDateTime(tz.local, now.year, now.month, now.day, 21, 0);
      if (loggedToday || evening.isBefore(tz.TZDateTime.now(tz.local))) {
        evening = evening.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        _eveningReminderId,
        'PulseTrack • Вечерний чек-ин',
        reminderBody,
        evening,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );

      if (await isMotivationEnabled()) {
        var midday = tz.TZDateTime(tz.local, now.year, now.month, now.day, 13, 30);
        if (midday.isBefore(tz.TZDateTime.now(tz.local))) {
          midday = midday.add(const Duration(days: 1));
        }
        await _plugin.zonedSchedule(
          _motivationId,
          'PulseTrack • Фокус дня',
          motivationBody,
          midday,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } else {
        await _plugin.cancel(_motivationId);
      }
    } else if (Platform.isLinux) {
      // On Linux desktop, show a gentle notification if nothing was logged today yet
      if (!loggedToday && now.hour >= 19) {
        await _plugin.show(
          _eveningReminderId,
          'PulseTrack • Вечерний чек-ин',
          reminderBody,
          const NotificationDetails(linux: LinuxNotificationDetails()),
        );
      }
    } else if (Platform.isWindows) {
      // On Windows, native toast via PowerShell WinRT without extra network/permissions
      if (!loggedToday && now.hour >= 19) {
        await _showWindowsToast('PulseTrack • Вечерний чек-ин', reminderBody);
      }
    }
  }

  Future<void> sendTestMotivation() async {
    await init();
    final quote = _motivationalQuotes[Random().nextInt(_motivationalQuotes.length)];
    if (Platform.isAndroid || Platform.isLinux) {
      await _plugin.show(
        _motivationId,
        'PulseTrack • Фокус дня',
        quote,
        const NotificationDetails(
          android: AndroidNotificationDetails('pulsetrack_reminders', 'Напоминания и дисциплина'),
          linux: LinuxNotificationDetails(),
        ),
      );
    } else if (Platform.isWindows) {
      await _showWindowsToast('PulseTrack • Фокус дня', quote);
    }
  }

  Future<void> _showWindowsToast(String title, String body) async {
    final safeTitle = title.replaceAll("'", "''");
    final safeBody = body.replaceAll("'", "''");
    final script = '''
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
\$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
\$xml.LoadXml("<toast><visual><binding template='ToastGeneric'><text>$safeTitle</text><text>$safeBody</text></binding></visual></toast>")
\$toast = [Windows.UI.Notifications.ToastNotification]::new(\$xml)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("PulseTrack").Show(\$toast)
''';
    await Process.run('powershell', ['-NoProfile', '-Command', script]);
  }
}
