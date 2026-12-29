import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../data/db_helper.dart';
import '../theme/app_theme.dart';

class NotificationConfig {
  final bool enabled;
  final bool motivationEnabled;
  final int intervalHours; // 1, 2, 3, 4, 6, 8, 12, 24 (24 = once daily)
  final int startHour; // active window start (0..23)
  final int endHour; // active window end (0..23)

  const NotificationConfig({
    this.enabled = false,
    this.motivationEnabled = true,
    this.intervalHours = 3,
    this.startHour = 9,
    this.endHour = 22,
  });

  String get intervalLabel => intervalHours >= 24 ? '1 раз в день' : 'Каждые $intervalHours ч';
}

class InAppNotificationMessage {
  final String title;
  final String body;
  final DateTime timestamp;
  const InAppNotificationMessage(this.title, this.body, this.timestamp);
}

class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  static const _askedKey = 'notif_permission_asked';
  static const _enabledKey = 'notif_enabled';
  static const _motivationEnabledKey = 'notif_motivation_enabled';
  static const _intervalHoursKey = 'notif_interval_hours';
  static const _startHourKey = 'notif_start_hour';
  static const _endHourKey = 'notif_end_hour';
  static const _lastFiredEpochKey = 'notif_last_fired_ms';

  static const int _baseReminderId = 1001;
  static const _psAumid = r'{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe';

  final _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<InAppNotificationMessage> _inAppStream = StreamController.broadcast();
  Stream<InAppNotificationMessage> get inAppNotifications => _inAppStream.stream;

  bool _initialized = false;
  Timer? _desktopTimer;

  static const List<String> _gentleReminders = [
    'Спокойный чек-ин: загляни отметить привычки, воду и проверить задачи в календаре.',
    'Пара минут для фокуса: обнови прогресс дня, сон или питание в PulseTrack.',
    'Проверь свой ритм на сегодня — даже маленькая отметка держит серию живой.',
  ];

  static const List<String> _motivationalQuotes = [
    'Дисциплина — это выбор между тем, что хочется сейчас, и тем, кем ты хочешь стать.',
    'Маленький шаг каждый день сильнее редкого рывка. Сделай свою норму на сегодня.',
    'Фокус и система побеждают хаос. Держи темп.',
    'Тихая ежедневная работа всегда даёт самый громкий результат.',
    'Сделай сегодня то, за что скажешь себе спасибо через год.',
    'Состояние потока приходит через действие. Закрой следующую задачу.',
  ];

  Future<void> init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _setLocalTimezoneByOffset();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const linuxInit = LinuxInitializationSettings(defaultActionName: 'Открыть PulseTrack');
    const initSettings = InitializationSettings(android: androidInit, linux: linuxInit);

    if (Platform.isAndroid || Platform.isLinux) {
      await _plugin.initialize(initSettings);
    }
    _initialized = true;
    _startDesktopScheduler();
  }

  void _setLocalTimezoneByOffset() {
    final offsetHours = DateTime.now().timeZoneOffset.inHours;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.currentTimeZone.offset == offsetHours * 3600000) {
        tz.setLocalLocation(loc);
        return;
      }
    }
    tz.setLocalLocation(tz.UTC);
  }

  Future<NotificationConfig> getConfig() async {
    final p = await SharedPreferences.getInstance();
    return NotificationConfig(
      enabled: p.getBool(_enabledKey) ?? false,
      motivationEnabled: p.getBool(_motivationEnabledKey) ?? true,
      intervalHours: (p.getInt(_intervalHoursKey) ?? 3).clamp(1, 24),
      startHour: (p.getInt(_startHourKey) ?? 9).clamp(0, 23),
      endHour: (p.getInt(_endHourKey) ?? 22).clamp(0, 23),
    );
  }

  Future<bool> isEnabled() async => (await getConfig()).enabled;
  Future<bool> isMotivationEnabled() async => (await getConfig()).motivationEnabled;

  Future<void> saveConfig(NotificationConfig cfg, {bool requestOsPermission = true}) async {
    await init();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_enabledKey, cfg.enabled);
    await p.setBool(_motivationEnabledKey, cfg.motivationEnabled);
    await p.setInt(_intervalHoursKey, cfg.intervalHours.clamp(1, 24));
    await p.setInt(_startHourKey, cfg.startHour.clamp(0, 23));
    await p.setInt(_endHourKey, cfg.endHour.clamp(0, 23));

    if (!cfg.enabled) {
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

  Future<void> setEnabled(bool value, {bool requestOsPermission = true}) async {
    final cur = await getConfig();
    await saveConfig(
      NotificationConfig(
        enabled: value,
        motivationEnabled: cur.motivationEnabled,
        intervalHours: cur.intervalHours,
        startHour: cur.startHour,
        endHour: cur.endHour,
      ),
      requestOsPermission: requestOsPermission,
    );
  }

  Future<void> setMotivationEnabled(bool value) async {
    final cur = await getConfig();
    await saveConfig(
      NotificationConfig(
        enabled: cur.enabled,
        motivationEnabled: value,
        intervalHours: cur.intervalHours,
        startHour: cur.startHour,
        endHour: cur.endHour,
      ),
      requestOsPermission: false,
    );
  }

  /// Shown once on first launch; lets the user immediately customize frequency & hours.
  Future<void> askOnFirstLaunch(BuildContext context) async {
    await init();
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_askedKey) ?? false) {
      if (await isEnabled()) await scheduleAdaptiveNotifications();
      return;
    }
    if (!context.mounted) return;

    final c = PlannerColors.of(context);
    int interval = 3;
    int startH = 9;
    int endH = 22;
    bool motivation = true;

    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: c.surface,
          title: Text('Настройка напоминаний', style: TextStyle(color: c.ink)),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PulseTrack может отправлять локальные уведомления без интернета, чтобы мягко напоминать о привычках, воде, сне и задачах.',
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
                const SizedBox(height: 14),
                Text('Частота напоминаний', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.ink)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [1, 2, 3, 4, 6, 12, 24].map((h) {
                    final sel = interval == h;
                    return ChoiceChip(
                      label: Text(h == 24 ? '1 раз/день' : 'Каждые $h ч'),
                      selected: sel,
                      onSelected: (_) => setS(() => interval = h),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Активные часы: с $startH:00 до $endH:00', style: TextStyle(fontSize: 12.5, color: c.ink)),
                  ],
                ),
                RangeSlider(
                  values: RangeValues(startH.toDouble(), endH.toDouble()),
                  min: 6,
                  max: 23,
                  divisions: 17,
                  onChanged: (r) => setS(() {
                    startH = r.start.round();
                    endH = r.end.round();
                  }),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Мотивационные заметки', style: TextStyle(fontSize: 13.5, color: c.ink)),
                  subtitle: Text('Чередовать напоминания с короткими фразами фокуса', style: TextStyle(fontSize: 11.5, color: c.muted)),
                  value: motivation,
                  onChanged: (v) => setS(() => motivation = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Позже')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Включить уведомления')),
          ],
        ),
      ),
    );

    await p.setBool(_askedKey, true);
    if (agreed == true) {
      await saveConfig(
        NotificationConfig(
          enabled: true,
          motivationEnabled: motivation,
          intervalHours: interval,
          startHour: startH,
          endHour: endH,
        ),
        requestOsPermission: true,
      );
      await sendTestMotivation();
    } else {
      await setEnabled(false, requestOsPermission: false);
    }
  }

  /// Periodic timer for Windows & Linux so reminders actually fire while the app is open.
  void _startDesktopScheduler() {
    if (!Platform.isWindows && !Platform.isLinux) return;
    _desktopTimer?.cancel();
    _desktopTimer = Timer.periodic(const Duration(minutes: 1), (_) => _checkAndFireDesktop());
  }

  Future<void> _checkAndFireDesktop() async {
    final cfg = await getConfig();
    if (!cfg.enabled) return;

    final now = DateTime.now();
    if (now.hour < cfg.startHour || now.hour > cfg.endHour) return;

    final p = await SharedPreferences.getInstance();
    final lastMs = p.getInt(_lastFiredEpochKey) ?? 0;
    final elapsedMin = (now.millisecondsSinceEpoch - lastMs) / 60000.0;
    if (lastMs > 0 && elapsedMin < cfg.intervalHours * 60.0) return;

    await p.setInt(_lastFiredEpochKey, now.millisecondsSinceEpoch);

    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final waterToday = await DbHelper.instance.getWaterForDate(todayKey);
    final rnd = Random();
    final useMotivation = cfg.motivationEnabled && (waterToday > 0 || rnd.nextBool());
    final title = useMotivation ? 'PulseTrack • Фокус дня' : 'PulseTrack • Напоминание';
    final body = useMotivation
        ? _motivationalQuotes[rnd.nextInt(_motivationalQuotes.length)]
        : _gentleReminders[rnd.nextInt(_gentleReminders.length)];

    await _deliverNow(title, body);
  }

  Future<void> scheduleAdaptiveNotifications() async {
    await init();
    final cfg = await getConfig();
    if (!cfg.enabled) return;

    if (Platform.isAndroid) {
      await _plugin.cancelAll();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'pulsetrack_reminders',
          'Напоминания и дисциплина',
          channelDescription: 'Настраиваемые локальные напоминания',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      );

      final now = tz.TZDateTime.now(tz.local);
      final hours = <int>[];
      if (cfg.intervalHours >= 24) {
        hours.add(cfg.endHour.clamp(8, 22));
      } else {
        for (int h = cfg.startHour; h <= cfg.endHour; h += cfg.intervalHours) {
          hours.add(h);
          if (hours.length >= 10) break;
        }
      }

      final rnd = Random();
      for (int i = 0; i < hours.length; i++) {
        var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hours[i], 0);
        if (scheduled.isBefore(now)) {
          scheduled = scheduled.add(const Duration(days: 1));
        }
        final useMot = cfg.motivationEnabled && i.isOdd;
        await _plugin.zonedSchedule(
          _baseReminderId + i,
          useMot ? 'PulseTrack • Фокус дня' : 'PulseTrack • Чек-ин',
          useMot
              ? _motivationalQuotes[rnd.nextInt(_motivationalQuotes.length)]
              : _gentleReminders[rnd.nextInt(_gentleReminders.length)],
          scheduled,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    } else if (Platform.isWindows || Platform.isLinux) {
      _startDesktopScheduler();
    }
  }

  /// Read-only check: returns false if Windows system notifications are globally disabled (`ToastEnabled = 0`).
  Future<bool> isWindowsToastGloballyEnabled() async {
    if (!Platform.isWindows) return true;
    try {
      final res = await Process.run('reg', [
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications',
        '/v',
        'ToastEnabled',
      ]);
      if (res.exitCode != 0) return true;
      final out = res.stdout.toString();
      if (out.contains('0x0')) return false;
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openWindowsNotificationSettings() async {
    if (!Platform.isWindows) return;
    try {
      await Process.run('cmd', ['/c', 'start', 'ms-settings:notifications']);
    } catch (_) {}
  }

  /// Sends an immediate notification and returns a human-readable diagnostic status.
  Future<String> sendTestMotivation() async {
    await init();
    final quote = _motivationalQuotes[Random().nextInt(_motivationalQuotes.length)];
    return _deliverNow('PulseTrack • Проверка уведомлений', quote);
  }

  Future<String> _deliverNow(String title, String body) async {
    // Always publish to in-app toast banner so user never misses a notification
    _inAppStream.add(InAppNotificationMessage(title, body, DateTime.now()));

    if (Platform.isAndroid || Platform.isLinux) {
      try {
        await _plugin.show(
          _baseReminderId,
          title,
          body,
          const NotificationDetails(
            android: AndroidNotificationDetails('pulsetrack_reminders', 'Напоминания и дисциплина'),
            linux: LinuxNotificationDetails(),
          ),
        );
        return 'Системное уведомление отправлено.';
      } catch (_) {
        return 'Показан встроенный баннер (системные уведомления недоступны).';
      }
    }

    if (Platform.isWindows) {
      final ok = await _showWindowsToast(title, body);
      return ok
          ? 'Отправлено в Windows Центр уведомлений + встроенный баннер.'
          : 'Показан встроенный баннер внутри PulseTrack (проверьте «Не беспокоить» / уведомления PowerShell в Windows).';
    }
    return 'Уведомление показано.';
  }

  String _xmlEscape(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  Future<bool> _showWindowsToast(String title, String body) async {
    final safeTitle = _xmlEscape(title).replaceAll('`', '');
    final safeBody = _xmlEscape(body).replaceAll('`', '');
    final script = '''
try {
  [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
  [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
  \$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
  \$xml.LoadXml('<toast><visual><binding template="ToastGeneric"><text>$safeTitle</text><text>$safeBody</text></binding></visual></toast>')
  \$toast = [Windows.UI.Notifications.ToastNotification]::new(\$xml)
  [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('$_psAumid').Show(\$toast)
  exit 0
} catch {
  exit 1
}
''';
    try {
      final res = await Process.run('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', script]);
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
