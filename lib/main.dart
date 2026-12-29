import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';
import 'data/db_helper.dart';
import 'models/models.dart';
import 'screens/body_metrics_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/habits_screen.dart';
import 'screens/nutrition_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sleep_screen.dart';
import 'screens/summary_screen.dart';
import 'screens/workouts_screen.dart';
import 'services/health_calculator.dart';
import 'services/notification_service.dart';
import 'services/offline_integrations.dart';
import 'theme/app_theme.dart';
import 'widgets/pin_gate.dart';
import 'widgets/talmo_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux) {
    await windowManager.ensureInitialized();
    const opts = WindowOptions(
      size: Size(1360, 860),
      minimumSize: Size(400, 620),
      center: true,
      title: 'PulseTrack',
    );
    windowManager.waitUntilReadyToShow(opts, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }
  runApp(const PulseTrackApp());
}

class PulseTrackApp extends StatefulWidget {
  const PulseTrackApp({super.key});

  @override
  State<PulseTrackApp> createState() => _PulseTrackAppState();
}

class _PulseTrackAppState extends State<PulseTrackApp> with SingleTickerProviderStateMixin {
  static const _darkPrefKey = 'pulsetrack_is_dark';

  bool _checkedPin = false;
  bool _unlocked = false;
  bool _isDark = false;
  bool _animatingTheme = false;
  Offset _revealCenter = const Offset(1000, 40);
  late final AnimationController _themeAnim;

  @override
  void initState() {
    super.initState();
    _themeAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 440));
    _initApp();
  }

  @override
  void dispose() {
    _themeAnim.dispose();
    super.dispose();
  }

  Future<void> _initApp() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDark = prefs.getBool(_darkPrefKey) ?? false;
    final has = await PinService.hasPin();
    if (!mounted) return;
    setState(() {
      _isDark = savedDark;
      _checkedPin = true;
      _unlocked = !has;
    });
  }

  Future<void> _toggleTheme([Offset? origin]) async {
    if (_animatingTheme) return;
    final next = !_isDark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkPrefKey, next);

    if (origin != null) {
      _revealCenter = origin;
    }
    setState(() {
      _animatingTheme = true;
      _isDark = next;
    });
    await _themeAnim.forward(from: 0);
    if (!mounted) return;
    setState(() => _animatingTheme = false);
  }

  @override
  Widget build(BuildContext context) {
    final themeData = AppTheme.buildTheme(isDark: _isDark);
    return MaterialApp(
      title: 'PulseTrack',
      debugShowCheckedModeBanner: false,
      theme: themeData,
      home: !_checkedPin
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (_unlocked
              ? AnimatedBuilder(
                  animation: _themeAnim,
                  builder: (_, child) {
                    if (!_animatingTheme) return child!;
                    return ClipPath(
                      clipper: CircularRevealClipper(
                        fraction: Curves.easeOutCubic.transform(_themeAnim.value),
                        center: _revealCenter,
                      ),
                      child: child,
                    );
                  },
                  child: AppShell(isDark: _isDark, onToggleTheme: _toggleTheme),
                )
              : PinLockScreen(onUnlocked: () => setState(() => _unlocked = true))),
    );
  }
}

class AppShell extends StatefulWidget {
  final bool isDark;
  final void Function([Offset? origin]) onToggleTheme;

  const AppShell({super.key, required this.isDark, required this.onToggleTheme});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _layoutPrefKey = 'pulsetrack_vertical_layout';
  static const _scalePrefKey = 'pulsetrack_ui_scale';
  static const _onboardingKey = 'pulsetrack_onboarding_done';
  static const _monthsRu = ['Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'];

  int _tabIndex = 0; // 0..7 normal tabs, 8 = Settings
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  bool _isVerticalDesktop = false;
  double _uiScale = 1.0;
  double _pinchBaseScale = 1.0;
  int _refreshCounter = 0;

  StreamSubscription<InAppNotificationMessage>? _notifSub;
  InAppNotificationMessage? _activeBanner;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
    _notifSub = NotificationService.instance.inAppNotifications.listen((msg) {
      if (!mounted) return;
      _bannerTimer?.cancel();
      setState(() => _activeBanner = msg);
      _bannerTimer = Timer(const Duration(seconds: 7), () {
        if (mounted) setState(() => _activeBanner = null);
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _maybeShowOnboarding();
      if (mounted) {
        await NotificationService.instance.askOnFirstLaunch(context);
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    _notifSub?.cancel();
    _bannerTimer?.cancel();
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

  Future<void> _maybeShowOnboarding() async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_onboardingKey) ?? false) return;
    if (!mounted) return;

    final c = PlannerColors.of(context);
    final selectedHabits = <String>{'Выпить дневную норму воды', 'Физическая активность', 'Лечь спать вовремя'};
    const choices = [
      'Выпить дневную норму воды',
      'Физическая активность',
      'Лечь спать вовремя',
      '10 000 шагов',
      'Осознанное питание',
      'Чтение 30 минут',
    ];
    FitnessGoalMode goal = FitnessGoalMode.maintain;
    final waterCtrl = TextEditingController(text: '2500');

    final apply = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: c.surface,
          title: Text('Добро пожаловать в PulseTrack', style: TextStyle(color: c.ink, fontSize: 19, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Настройте базовые цели под себя. Всё можно изменить позже в Настройках.', style: TextStyle(fontSize: 13, color: c.muted)),
                  const SizedBox(height: 14),
                  Text('Ваша цель по форме:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.ink)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: FitnessGoalMode.values.map((m) => ChoiceChip(
                          label: Text(m.label, style: const TextStyle(fontSize: 12)),
                          selected: goal == m,
                          onSelected: (_) => setS(() => goal = m),
                        )).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: waterCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Цель воды в день (мл)', isDense: true),
                  ),
                  const SizedBox(height: 12),
                  Text('Стартовые привычки (можно выбрать любые):', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.ink)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: choices.map((ch) {
                      final sel = selectedHabits.contains(ch);
                      return FilterChip(
                        label: Text(ch, style: const TextStyle(fontSize: 11.8)),
                        selected: sel,
                        onSelected: (v) => setS(() {
                          if (v) {
                            selectedHabits.add(ch);
                          } else {
                            selectedHabits.remove(ch);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Оставить по умолчанию')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Сохранить и начать')),
          ],
        ),
      ),
    );

    await p.setBool(_onboardingKey, true);
    if (apply == true) {
      final w = (int.tryParse(waterCtrl.text.trim()) ?? 2500).clamp(500, 8000);
      final curProf = await UserProfileSettings.load();
      await UserProfileSettings(
        sex: curProf.sex,
        age: curProf.age,
        activity: curProf.activity,
        goal: goal,
        waterGoalMl: w,
        sleepGoalHours: curProf.sleepGoalHours,
      ).save();

      final existingHabits = await DbHelper.instance.getHabits();
      final existingNames = existingHabits.map((e) => e.name.toLowerCase()).toSet();
      for (final hName in selectedHabits) {
        if (!existingNames.contains(hName.toLowerCase())) {
          await DbHelper.instance.addHabit(Habit(name: hName, category: 'Здоровье'));
        }
      }
      if (mounted) setState(() => _refreshCounter++);
    }
  }

  /// ACTUALLY resizes the native Windows/Linux window when toggling Vertical / Horizontal mode!
  Future<void> _toggleDesktopLayout() async {
    final next = !_isVerticalDesktop;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_layoutPrefKey, next);
    setState(() => _isVerticalDesktop = next);

    if (Platform.isWindows || Platform.isLinux) {
      try {
        final isMax = await windowManager.isMaximized();
        if (isMax) await windowManager.unmaximize();
        await windowManager.setSize(next ? const Size(460, 860) : const Size(1360, 860));
        await windowManager.center();
      } catch (_) {}
    }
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
    final c = PlannerColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Удалить все данные?', style: TextStyle(color: c.ink)),
        content: Text('Все привычки, сон, тренировки, питание, замеры и задачи будут удалены с этого устройства.', style: TextStyle(color: c.muted)),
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
    await DbHelper.instance.clearAllUserData();
    if (mounted) {
      setState(() => _refreshCounter++);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Все локальные данные удалены')));
    }
  }

  Future<void> _openQuickAddMenu() async {
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22),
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
              icon: const Icon(Icons.restaurant_outlined, size: 18),
              label: const Text('Записать еду'),
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _tabIndex = 5);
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
            OutlinedButton.icon(
              icon: const Icon(Icons.event_outlined, size: 18),
              label: const Text('Новое событие'),
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _tabIndex = 1);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundIconBtn(PlannerColors c, IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: c.raised, shape: BoxShape.circle, border: Border.all(color: c.border), boxShadow: c.shadow),
          child: Icon(icon, size: 18, color: c.ink),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final isMobile = width < 760 || _isVerticalDesktop;
    final compactNav = width < 1340;

    const navItems = [
      (icon: Icons.grid_view_rounded, label: 'Сегодня'),
      (icon: Icons.calendar_today_outlined, label: 'Календарь'),
      (icon: Icons.check_box_outlined, label: 'Привычки'),
      (icon: Icons.bedtime_outlined, label: 'Сон 365'),
      (icon: Icons.fitness_center, label: 'Спорт'),
      (icon: Icons.restaurant_outlined, label: 'Питание'),
      (icon: Icons.monitor_weight_outlined, label: 'Параметры'),
      (icon: Icons.bar_chart_rounded, label: 'Итоги'),
    ];

    final screens = [
      DashboardScreen(
        key: ValueKey('d_$_refreshCounter'),
        year: _selectedYear,
        month: _selectedMonth,
        isVerticalLayout: isMobile,
        onNavigateToHabits: () => setState(() => _tabIndex = 2),
        onNavigateToSleep: () => setState(() => _tabIndex = 3),
        onNavigateToWorkouts: () => setState(() => _tabIndex = 4),
        onNavigateToCalendar: () => setState(() => _tabIndex = 1),
        onNavigateToNutrition: () => setState(() => _tabIndex = 5),
      ),
      CalendarScreen(key: ValueKey('c_$_refreshCounter'), year: _selectedYear, month: _selectedMonth, onOpenNutrition: () => setState(() => _tabIndex = 5)),
      HabitsScreen(key: ValueKey('h_$_refreshCounter'), year: _selectedYear, month: _selectedMonth),
      SleepScreen(key: ValueKey('s_$_refreshCounter'), year: _selectedYear),
      WorkoutsScreen(key: ValueKey('w_$_refreshCounter'), year: _selectedYear),
      NutritionScreen(key: ValueKey('n_$_refreshCounter')),
      BodyMetricsScreen(key: ValueKey('b_$_refreshCounter')),
      SummaryScreen(key: ValueKey('sum_$_refreshCounter'), year: _selectedYear, month: _selectedMonth),
      SettingsScreen(
        key: ValueKey('set_$_refreshCounter'),
        isDark: widget.isDark,
        onToggleTheme: () => widget.onToggleTheme(Offset(width - 140, 32)),
        isVerticalDesktop: _isVerticalDesktop,
        onToggleDesktopLayout: _toggleDesktopLayout,
        uiScale: _uiScale,
        onScaleChange: _setScale,
        onExportObsidian: _exportObsidian,
        onExportIcs: _exportIcs,
        onImportIcs: _importIcs,
        onExportBackup: _exportBackup,
        onImportBackup: _importBackup,
        onDeleteAllData: _confirmDeleteAllData,
        onProfileUpdated: () => setState(() => _refreshCounter++),
      ),
    ];

    final topBar = Container(
      color: c.bg,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24, vertical: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1480),
          child: Row(
            children: [
              // Brand mark
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => setState(() => _tabIndex = 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: c.pillBg, shape: BoxShape.circle),
                      child: Text('PT', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: c.pillFg)),
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 9),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('PulseTrack', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink, letterSpacing: -0.4, height: 1.05)),
                          Text('v2.0 · Local OS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.muted)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Spacer(),

              if (!isMobile)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(99), border: Border.all(color: c.border), boxShadow: c.shadow),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(navItems.length, (i) {
                      final active = _tabIndex == i;
                      final item = navItems[i];
                      return Tooltip(
                        message: item.label,
                        child: InkWell(
                          onTap: () => setState(() => _tabIndex = i),
                          borderRadius: BorderRadius.circular(99),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            height: 38,
                            padding: EdgeInsets.symmetric(horizontal: compactNav ? 10 : (active ? 14 : 11)),
                            decoration: BoxDecoration(color: active ? c.pillBg : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(item.icon, size: 16.5, color: active ? c.pillFg : c.ink),
                                if (!compactNav) ...[
                                  const SizedBox(width: 6),
                                  Text(item.label, style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w600, color: active ? c.pillFg : c.ink)),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

              const Spacer(),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isMobile) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(99), border: Border.all(color: c.border), boxShadow: c.shadow),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () => setState(() {
                              if (_selectedMonth == 1) {
                                _selectedMonth = 12;
                                _selectedYear--;
                              } else {
                                _selectedMonth--;
                              }
                            }),
                            child: Padding(padding: const EdgeInsets.all(3), child: Icon(Icons.chevron_left, size: 15, color: c.ink)),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Text('${_monthsRu[_selectedMonth - 1]} $_selectedYear', style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w600, color: c.ink)),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () => setState(() {
                              if (_selectedMonth == 12) {
                                _selectedMonth = 1;
                                _selectedYear++;
                              } else {
                                _selectedMonth++;
                              }
                            }),
                            child: Padding(padding: const EdgeInsets.all(3), child: Icon(Icons.chevron_right, size: 15, color: c.ink)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  _roundIconBtn(
                    c,
                    widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                    widget.isDark ? 'Светлая тема' : 'Тёмная тема',
                    () => widget.onToggleTheme(Offset(width - 135, 32)),
                  ),
                  const SizedBox(width: 7),
                  if (Platform.isWindows || Platform.isLinux) ...[
                    _roundIconBtn(
                      c,
                      _isVerticalDesktop ? Icons.stay_current_landscape : Icons.stay_current_portrait,
                      _isVerticalDesktop ? 'Горизонтальное окно' : 'Вертикальное окно',
                      _toggleDesktopLayout,
                    ),
                    const SizedBox(width: 7),
                  ],
                  PopupMenuButton<String>(
                    color: c.raised,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: c.raised, shape: BoxShape.circle, border: Border.all(color: c.border), boxShadow: c.shadow),
                      child: Icon(Icons.more_horiz, size: 18, color: c.ink),
                    ),
                    onSelected: (v) {
                      if (v == 'settings') setState(() => _tabIndex = 8);
                      if (v == 'obsidian') _exportObsidian();
                      if (v == 'export_ics') _exportIcs();
                      if (v == 'import_ics') _importIcs();
                      if (v == 'export') _exportBackup();
                      if (v == 'import') _importBackup();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(enabled: false, child: Text('Масштаб: ${(_uiScale * 100).round()}% (Ctrl +/-/0)', style: TextStyle(fontSize: 11.5, color: c.muted))),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'settings',
                        child: Row(children: [Icon(Icons.settings_outlined, size: 17), SizedBox(width: 8), Text('Настройки', style: TextStyle(fontWeight: FontWeight.w600))]),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'obsidian', child: Text('Экспорт в Obsidian (.md)')),
                      const PopupMenuItem(value: 'export_ics', child: Text('Экспорт календаря (.ics)')),
                      const PopupMenuItem(value: 'import_ics', child: Text('Импорт .ics (Google Calendar)')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'export', child: Text('Экспорт бэкапа (JSON)')),
                      const PopupMenuItem(value: 'import', child: Text('Импорт бэкапа (JSON)')),
                    ],
                  ),
                  if (!isMobile) ...[
                    const SizedBox(width: 7),
                    FilledButton.icon(
                      onPressed: _openQuickAddMenu,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Новое'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final mainContent = AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
      child: KeyedSubtree(key: ValueKey('tab_$_tabIndex'), child: screens[_tabIndex]),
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
        child: Scaffold(
          backgroundColor: c.bg,
          body: SafeArea(
            child: Stack(
              children: [
                Column(children: [topBar, Expanded(child: mainContent)]),
                // In-app floating notification banner (guaranteed visible even if OS DND is on!)
                if (_activeBanner != null)
                  Positioned(
                    top: 68,
                    right: 20,
                    left: isMobile ? 20 : null,
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 380),
                        padding: const EdgeInsets.all(14),
                        decoration: c.card(inverted: true, radius: 18),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.notifications_active, color: Color(0xFF6AD092), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_activeBanner!.title, style: TextStyle(color: c.inkCardText, fontWeight: FontWeight.w700, fontSize: 13)),
                                  const SizedBox(height: 3),
                                  Text(_activeBanner!.body, style: TextStyle(color: c.inkCardMuted, fontSize: 12.2)),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close, size: 16, color: c.inkCardMuted),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () => setState(() => _activeBanner = null),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: isMobile
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Container(
                    height: 58,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(22), border: Border.all(color: c.border), boxShadow: c.shadow),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: List.generate(navItems.length, (i) {
                          final active = _tabIndex == i;
                          final item = navItems[i];
                          return Tooltip(
                            message: item.label,
                            child: InkWell(
                              onTap: () => setState(() => _tabIndex = i),
                              borderRadius: BorderRadius.circular(16),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                decoration: BoxDecoration(color: active ? c.pillBg : Colors.transparent, borderRadius: BorderRadius.circular(16)),
                                child: Icon(item.icon, size: 19, color: active ? c.pillFg : c.ink),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
