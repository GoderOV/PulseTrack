import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/db_helper.dart';
import 'models/models.dart';
import 'screens/body_metrics_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/habits_screen.dart';
import 'screens/sleep_screen.dart';
import 'screens/summary_screen.dart';
import 'screens/workouts_screen.dart';
import 'services/notification_service.dart';
import 'services/offline_integrations.dart';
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
  static const _accentPrefKey = 'pulsetrack_accent';
  static const _darkPrefKey = 'pulsetrack_is_dark';

  bool _checkedPin = false;
  bool _unlocked = false;
  bool _isDark = false; // Crisp alabaster light theme matching @10019.8 Reel
  AppAccent _accent = AppAccent.coral;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    final prefs = await SharedPreferences.getInstance();
    final savedAccent = AppAccent.fromName(prefs.getString(_accentPrefKey));
    final savedDark = prefs.getBool(_darkPrefKey) ?? false;
    final has = await PinService.hasPin();
    if (!mounted) return;
    setState(() {
      _accent = savedAccent;
      _isDark = savedDark;
      _checkedPin = true;
      _unlocked = !has;
    });
  }

  Future<void> _changeAccent(AppAccent next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accentPrefKey, next.name);
    setState(() => _accent = next);
  }

  Future<void> _toggleTheme() async {
    final next = !_isDark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkPrefKey, next);
    setState(() => _isDark = next);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PulseTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(isDark: _isDark, accent: _accent.color),
      home: !_checkedPin
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (_unlocked
              ? AppShell(
                  isDark: _isDark,
                  onToggleTheme: _toggleTheme,
                  currentAccent: _accent,
                  onAccentChanged: _changeAccent,
                )
              : PinLockScreen(onUnlocked: () => setState(() => _unlocked = true))),
    );
  }
}

class AppShell extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  final AppAccent currentAccent;
  final ValueChanged<AppAccent> onAccentChanged;

  const AppShell({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
    required this.currentAccent,
    required this.onAccentChanged,
  });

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

  int _tabIndex = 0;
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  bool _isVerticalDesktop = false;
  double _uiScale = 1.0;
  double _pinchBaseScale = 1.0;
  int _refreshCounter = 0;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.askOnFirstLaunch(context);
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    super.dispose();
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (!HardwareKeyboard.instance.isControlPressed) return false;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add || key == LogicalKeyboardKey.numpadAdd) {
      _zoomBy(0.05);
      return true;
    }
    if (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract) {
      _zoomBy(-0.05);
      return true;
    }
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      _setScale(1.0);
      return true;
    }
    return false;
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isVerticalDesktop = prefs.getBool(_layoutPrefKey) ?? false;
      _uiScale = (prefs.getDouble(_scalePrefKey) ?? 1.0).clamp(0.75, 1.45);
    });
  }

  Future<void> _toggleDesktopLayout() async {
    final next = !_isVerticalDesktop;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_layoutPrefKey, next);
    setState(() => _isVerticalDesktop = next);
  }

  Future<void> _setScale(double scale) async {
    final clamped = (scale * 20).round() / 20.0;
    final safe = clamped.clamp(0.75, 1.45);
    if ((safe - _uiScale).abs() < 0.01) return;
    setState(() => _uiScale = safe);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_scalePrefKey, safe);
  }

  void _zoomBy(double delta) => _setScale(_uiScale + delta);

  Future<void> _exportBackup() async {
    final jsonStr = await DbHelper.instance.exportAllToJson();
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Сохранить бэкап PulseTrack',
      fileName: 'pulsetrack-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json',
    );
    if (path != null) {
      await File(path).writeAsString(jsonStr);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Бэкап сохранён!')));
    }
  }

  Future<void> _importBackup() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    final filePath = res?.files.single.path;
    if (filePath == null) return;
    final content = await File(filePath).readAsString();
    await DbHelper.instance.importAllFromJson(content);
    if (mounted) {
      setState(() => _refreshCounter++);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Данные восстановлены!')));
    }
  }

  Future<void> _exportObsidian() async {
    final dirPath = await FilePicker.platform.getDirectoryPath(dialogTitle: 'Выберите папку в Obsidian Vault');
    if (dirPath == null) return;
    final savedPath = await OfflineIntegrations.exportTodayToObsidian(dirPath);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Сохранено: $savedPath')));
  }

  Future<void> _exportIcs() async {
    final ics = await OfflineIntegrations.exportCalendarToIcs();
    final path = await FilePicker.platform.saveFile(dialogTitle: 'Экспорт календаря (.ics)', fileName: 'pulsetrack-calendar.ics');
    if (path != null) {
      await File(path).writeAsString(ics);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Календарь .ics сохранён!')));
    }
  }

  Future<void> _importIcs() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['ics']);
    final filePath = res?.files.single.path;
    if (filePath == null) return;
    final content = await File(filePath).readAsString();
    final count = await OfflineIntegrations.importCalendarFromIcs(content);
    if (mounted) {
      setState(() => _refreshCounter++);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Импортировано событий: $count')));
    }
  }

  Future<void> _confirmDeleteAllData() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить все данные?'),
        content: const Text(
          'Все привычки, сон, тренировки, замеры тела, вода, питание и задачи будут безвозвратно удалены с этого устройства.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PlannerColors.coral, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить всё'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final db = await DbHelper.instance.database;
    await db.transaction((txn) async {
      for (final t in ['habit_logs', 'habits', 'sleep_logs', 'water_logs', 'nutrition_logs', 'workouts', 'body_metrics', 'calendar_tasks']) {
        await txn.delete(t);
      }
    });
    if (mounted) {
      setState(() => _refreshCounter++);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Все локальные данные удалены')));
    }
  }

  Future<void> _openPinSettings() async {
    final ctrl = TextEditingController();
    final hasPin = await PinService.hasPin();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Локальный PIN-код'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hasPin ? 'PIN-код включён.' : 'PIN-код отключён. Введите новый для защиты входа.'),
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
          title: const Text('Настройка уведомлений'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Вечерние напоминания'),
                subtitle: const Text('Мягкий чек-ин в 21:00, если день не отмечен'),
                value: enabled,
                onChanged: (v) async {
                  await NotificationService.instance.setEnabled(v, requestOsPermission: true);
                  setDialogState(() => enabled = v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Мотивационные фразы'),
                subtitle: const Text('1 раз днём для поддержки дисциплины'),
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
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Готово'))],
        ),
      ),
    );
  }

  Future<void> _openQuickAddMenu() async {
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.water_drop_outlined, size: 18),
              label: const Text('+250 мл воды'),
              onPressed: () async {
                final cur = await DbHelper.instance.getWaterForDate(todayKey);
                await DbHelper.instance.setWaterForDate(todayKey, cur + 250);
                if (ctx.mounted) Navigator.pop(ctx);
                setState(() => _refreshCounter++);
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.bedtime_outlined, size: 18),
              label: const Text('Сон 8+ ч'),
              onPressed: () async {
                await DbHelper.instance.setSleepDay(todayKey, SleepLevel.green);
                if (ctx.mounted) Navigator.pop(ctx);
                setState(() => _refreshCounter++);
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: const Text('Задача'),
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _tabIndex = 1);
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.fitness_center, size: 18),
              label: const Text('Тренировка'),
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _tabIndex = 4);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final mq = MediaQuery.of(context);
    final isMobile = mq.size.width < 768;
    final effectiveVertical = isMobile || _isVerticalDesktop;

    const tabs = ['Сегодня', 'Календарь', 'Привычки', 'Сон 365', 'Спорт', 'Параметры', 'Итоги'];

    final screens = [
      DashboardScreen(
        key: ValueKey('d_$_refreshCounter'),
        year: _selectedYear,
        month: _selectedMonth,
        isVerticalLayout: effectiveVertical,
        onNavigateToHabits: () => setState(() => _tabIndex = 2),
        onNavigateToSleep: () => setState(() => _tabIndex = 3),
        onNavigateToWorkouts: () => setState(() => _tabIndex = 4),
        onNavigateToCalendar: () => setState(() => _tabIndex = 1),
      ),
      CalendarScreen(key: ValueKey('c_$_refreshCounter'), year: _selectedYear, month: _selectedMonth),
      HabitsScreen(key: ValueKey('h_$_refreshCounter'), year: _selectedYear, month: _selectedMonth),
      SleepScreen(key: ValueKey('s_$_refreshCounter'), year: _selectedYear),
      WorkoutsScreen(key: ValueKey('w_$_refreshCounter'), year: _selectedYear),
      BodyMetricsScreen(key: ValueKey('b_$_refreshCounter')),
      SummaryScreen(key: ValueKey('sum_$_refreshCounter'), year: _selectedYear, month: _selectedMonth),
    ];

    // Persistent Top Navigation Bar matching @10019.8 Planner Reel
    final topBar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Minimalist coral-dot + ring logo
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 28,
                        height: 20,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(width: 9, height: 9, decoration: const BoxDecoration(color: PlannerColors.coral, shape: BoxShape.circle)),
                            Positioned(
                              left: 10,
                              child: Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.muted.withOpacity(0.55), width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text('PulseTrack', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink)),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButton<int>(
                        value: _selectedMonth,
                        dropdownColor: c.surface,
                        underline: const SizedBox.shrink(),
                        style: TextStyle(fontSize: 12.5, color: c.ink, fontWeight: FontWeight.w500),
                        items: List.generate(12, (i) => DropdownMenuItem(value: i + 1, child: Text(_monthsRu[i]))),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedMonth = v);
                        },
                      ),
                      const SizedBox(width: 4),
                      DropdownButton<int>(
                        value: _selectedYear,
                        dropdownColor: c.surface,
                        underline: const SizedBox.shrink(),
                        style: TextStyle(fontSize: 12.5, color: c.ink, fontWeight: FontWeight.w500),
                        items: [DateTime.now().year - 1, DateTime.now().year, DateTime.now().year + 1]
                            .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedYear = v);
                        },
                      ),
                      const SizedBox(width: 4),
                      // Light / Dark theme toggle
                      IconButton(
                        tooltip: widget.isDark ? 'Светлая тема' : 'Тёмная тема',
                        icon: Icon(widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 18, color: c.ink),
                        onPressed: widget.onToggleTheme,
                      ),
                      // Scale badge
                      InkWell(
                        onTap: () => _setScale(1.0),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                          child: Text('${(_uiScale * 100).round()}%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.ink)),
                        ),
                      ),
                      if (!isMobile) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: _isVerticalDesktop ? 'Горизонтальный вид' : 'Вертикальный вид',
                          icon: Icon(_isVerticalDesktop ? Icons.stay_current_portrait : Icons.stay_current_landscape, size: 18, color: c.ink),
                          onPressed: _toggleDesktopLayout,
                        ),
                      ],
                      PopupMenuButton<String>(
                        icon: Icon(Icons.more_horiz, color: c.ink),
                        color: c.surface,
                        onSelected: (v) {
                          if (v == 'notif') _openNotificationSettings();
                          if (v == 'pin') _openPinSettings();
                          if (v == 'obsidian') _exportObsidian();
                          if (v == 'export_ics') _exportIcs();
                          if (v == 'import_ics') _importIcs();
                          if (v == 'export') _exportBackup();
                          if (v == 'import') _importBackup();
                          if (v == 'delete_all') _confirmDeleteAllData();
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'notif', child: Text('Уведомления и мотивация')),
                          PopupMenuItem(value: 'pin', child: Text('Настройка PIN-кода')),
                          PopupMenuDivider(),
                          PopupMenuItem(value: 'obsidian', child: Text('Экспорт в Obsidian (.md)')),
                          PopupMenuItem(value: 'export_ics', child: Text('Экспорт календаря (.ics)')),
                          PopupMenuItem(value: 'import_ics', child: Text('Импорт календаря (.ics)')),
                          PopupMenuDivider(),
                          PopupMenuItem(value: 'export', child: Text('Экспорт бэкапа (JSON)')),
                          PopupMenuItem(value: 'import', child: Text('Импорт бэкапа (JSON)')),
                          PopupMenuDivider(),
                          PopupMenuItem(value: 'delete_all', child: Text('Удалить все мои данные', style: TextStyle(color: PlannerColors.coral))),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Horizontal pill tab bar (1:1 from Reel)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ...List.generate(tabs.length, (i) {
                      final active = _tabIndex == i;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          onTap: () => setState(() => _tabIndex = i),
                          borderRadius: BorderRadius.circular(99),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutExpo,
                            padding: EdgeInsets.symmetric(horizontal: active ? 16 : 13, vertical: 6),
                            decoration: BoxDecoration(
                              color: active ? c.pillBg : Colors.transparent,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 220),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                                color: active ? c.pillFg : c.muted,
                              ),
                              child: Text(tabs[i]),
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: _openQuickAddMenu,
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                        child: Text('+ Быстро', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.ink)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final body = Container(
      color: c.bg,
      child: SafeArea(
        child: Column(
          children: [
            topBar,
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey('tab_$_tabIndex'),
                  child: _isVerticalDesktop && !isMobile
                      ? Center(
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 580),
                            decoration: BoxDecoration(border: Border.symmetric(vertical: BorderSide(color: c.border))),
                            child: screens[_tabIndex],
                          ),
                        )
                      : screens[_tabIndex],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: (event) {
        if (event is PointerScrollEvent && HardwareKeyboard.instance.isControlPressed) {
          _zoomBy(event.scrollDelta.dy < 0 ? 0.05 : -0.05);
        }
      },
      onPointerPanZoomStart: (_) => _pinchBaseScale = _uiScale,
      onPointerPanZoomUpdate: (event) {
        if ((event.scale - 1.0).abs() > 0.02) _setScale(_pinchBaseScale * event.scale);
      },
      child: MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.linear(_uiScale)),
        child: Scaffold(body: body),
      ),
    );
  }
}
