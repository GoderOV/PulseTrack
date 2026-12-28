import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/db_helper.dart';
import 'screens/body_metrics_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/habits_screen.dart';
import 'screens/sleep_screen.dart';
import 'screens/workouts_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'widgets/pin_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PulseTrackApp());
}

class PulseTrackApp extends StatefulWidget {
  const PulseTrackApp({super.key});

  @override
  State<PulseTrackApp> createState() => _PulseTrackAppState();
}

class _PulseTrackAppState extends State<PulseTrackApp> {
  bool _checkedPin = false;
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    _checkPin();
  }

  Future<void> _checkPin() async {
    final has = await PinService.hasPin();
    if (!mounted) return;
    setState(() {
      _checkedPin = true;
      _unlocked = !has;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PulseTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: !_checkedPin
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (_unlocked ? const AppShell() : PinLockScreen(onUnlocked: () => setState(() => _unlocked = true))),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _layoutPrefKey = 'pulsetrack_vertical_layout';
  static const _scalePrefKey = 'pulsetrack_ui_scale';
  static const _monthsRu = [
    'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
    'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'
  ];

  // 0 = Всё на одной странице (Overview), 1 = Привычки, 2 = Сон 365, 3 = Тренировки, 4 = Параметры, 5 = Календарь
  int _tabIndex = 0;
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  bool _isVerticalDesktop = false;
  double _uiScale = 1.0;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.askOnFirstLaunch(context);
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isVerticalDesktop = prefs.getBool(_layoutPrefKey) ?? false;
      _uiScale = prefs.getDouble(_scalePrefKey) ?? 1.0;
    });
  }

  Future<void> _toggleDesktopLayout() async {
    final next = !_isVerticalDesktop;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_layoutPrefKey, next);
    setState(() => _isVerticalDesktop = next);
  }

  Future<void> _setScale(double scale) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_scalePrefKey, scale);
    setState(() => _uiScale = scale);
  }

  Future<void> _exportBackup() async {
    final jsonStr = await DbHelper.instance.exportAllToJson();
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Сохранить бэкап PulseTrack',
      fileName: 'pulsetrack-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json',
    );
    if (path != null) {
      await File(path).writeAsString(jsonStr);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Бэкап сохранён!')));
      }
    }
  }

  Future<void> _importBackup() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    final filePath = res?.files.single.path;
    if (filePath == null) return;
    final content = await File(filePath).readAsString();
    await DbHelper.instance.importAllFromJson(content);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Данные восстановлены из бэкапа!')));
    }
  }

  Future<void> _openPinSettings() async {
    final ctrl = TextEditingController();
    final hasPin = await PinService.hasPin();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        title: const Text('Локальный PIN-код'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hasPin ? 'PIN-код сейчас включён.' : 'PIN-код отключён. Введите новый для защиты входа.',
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(controller: ctrl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Новый PIN-код')),
          ],
        ),
        actions: [
          if (hasPin)
            TextButton(
              onPressed: () async {
                await PinService.setPin(null);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Отключить PIN'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(
            onPressed: () async {
              final val = ctrl.text.trim();
              if (val.isNotEmpty) await PinService.setPin(val);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  Future<void> _openNotificationSettings() async {
    bool enabled = await NotificationService.instance.isEnabled();
    bool motivation = await NotificationService.instance.isMotivationEnabled();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.bgSurface,
          title: const Text('Настройка уведомлений'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Вечерние напоминания'),
                subtitle: const Text('Мягкий чек-ин в 21:00, если день не отмечен', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                value: enabled,
                onChanged: (v) async {
                  await NotificationService.instance.setEnabled(v, requestOsPermission: true);
                  setDialogState(() => enabled = v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Мотивационные фразы'),
                subtitle: const Text('1 раз днём для поддержки дисциплины', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                value: motivation,
                onChanged: enabled
                    ? (v) async {
                        await NotificationService.instance.setMotivationEnabled(v);
                        setDialogState(() => motivation = v);
                      }
                    : null,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => NotificationService.instance.sendTestMotivation(),
                icon: const Icon(Icons.notifications_active_outlined, size: 17),
                label: const Text('Проверить уведомление'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Готово')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final screenWidth = mq.size.width;
    final isMobile = screenWidth < 768;
    final effectiveVertical = isMobile || _isVerticalDesktop;

    const tabs = [
      'Всё (Обзор)',
      'Привычки',
      'Сон 365',
      'Тренировки',
      'Параметры',
      'Календарь',
    ];

    Widget buildAllInOne() {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DashboardScreen(
            year: _selectedYear,
            month: _selectedMonth,
            isVerticalLayout: effectiveVertical,
            onNavigateToHabits: () => setState(() => _tabIndex = 1),
            embedded: true,
          ),
          const SizedBox(height: 18),
          HabitsScreen(year: _selectedYear, month: _selectedMonth, embedded: true),
          const SizedBox(height: 18),
          SleepScreen(year: _selectedYear, embedded: true),
          const SizedBox(height: 18),
          CalendarScreen(year: _selectedYear, month: _selectedMonth, embedded: true),
        ],
      );
    }

    final screens = [
      buildAllInOne(),
      HabitsScreen(year: _selectedYear, month: _selectedMonth),
      SleepScreen(year: _selectedYear),
      WorkoutsScreen(year: _selectedYear),
      const BodyMetricsScreen(),
      CalendarScreen(year: _selectedYear, month: _selectedMonth),
    ];

    final topBar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bgSurface.withOpacity(0.65),
        border: Border(bottom: BorderSide(color: AppColors.borderMuted.withOpacity(0.35))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/icon.png', width: 28, height: 28),
                  const SizedBox(width: 10),
                  const Text('PulseTrack', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                ],
              ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<int>(
                    value: _selectedMonth,
                    dropdownColor: AppColors.bgElevated,
                    underline: const SizedBox.shrink(),
                    items: List.generate(12, (i) => DropdownMenuItem(value: i + 1, child: Text(_monthsRu[i]))),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedMonth = v);
                    },
                  ),
                  DropdownButton<int>(
                    value: _selectedYear,
                    dropdownColor: AppColors.bgElevated,
                    underline: const SizedBox.shrink(),
                    items: [DateTime.now().year - 1, DateTime.now().year, DateTime.now().year + 1]
                        .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedYear = v);
                    },
                  ),
                  // UI Scale Selector
                  Tooltip(
                    message: 'Масштаб интерфейса',
                    child: DropdownButton<double>(
                      value: _uiScale,
                      dropdownColor: AppColors.bgElevated,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 0.85, child: Text('85%')),
                        DropdownMenuItem(value: 0.95, child: Text('95%')),
                        DropdownMenuItem(value: 1.0, child: Text('100%')),
                        DropdownMenuItem(value: 1.15, child: Text('115%')),
                        DropdownMenuItem(value: 1.25, child: Text('125%')),
                      ],
                      onChanged: (v) {
                        if (v != null) _setScale(v);
                      },
                    ),
                  ),
                  if (!isMobile)
                    OutlinedButton.icon(
                      onPressed: _toggleDesktopLayout,
                      icon: Icon(_isVerticalDesktop ? Icons.stay_current_portrait : Icons.stay_current_landscape, size: 16),
                      label: Text(_isVerticalDesktop ? 'Вертикально' : 'Горизонтально'),
                    ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    color: AppColors.bgElevated,
                    onSelected: (v) {
                      if (v == 'export') _exportBackup();
                      if (v == 'import') _importBackup();
                      if (v == 'pin') _openPinSettings();
                      if (v == 'notif') _openNotificationSettings();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'notif', child: Text('Уведомления и мотивация')),
                      PopupMenuItem(value: 'pin', child: Text('Настройка PIN-кода')),
                      PopupMenuItem(value: 'export', child: Text('Экспорт бэкапа (JSON)')),
                      PopupMenuItem(value: 'import', child: Text('Импорт бэкапа (JSON)')),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Clean glass tab pills replacing heavy left sidebar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(tabs.length, (i) {
                final active = _tabIndex == i;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => _tabIndex = i),
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: active
                            ? const LinearGradient(colors: [AppColors.accentPeach, Color(0xFFE07A5F)])
                            : null,
                        color: active ? null : AppColors.bgDeep.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: active ? AppColors.accentPeach : AppColors.borderMuted.withOpacity(0.4),
                        ),
                      ),
                      child: Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? const Color(0xFF161E2F) : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );

    final shellBody = Container(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: SafeArea(
        child: Column(
          children: [
            topBar,
            Expanded(
              child: _isVerticalDesktop && !isMobile
                  ? Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 580),
                        decoration: BoxDecoration(
                          border: Border.symmetric(vertical: BorderSide(color: AppColors.borderMuted.withOpacity(0.25))),
                        ),
                        child: screens[_tabIndex],
                      ),
                    )
                  : screens[_tabIndex],
            ),
          ],
        ),
      ),
    );

    return MediaQuery(
      data: mq.copyWith(textScaler: TextScaler.linear(_uiScale)),
      child: Scaffold(body: shellBody),
    );
  }
}
