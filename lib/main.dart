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
  static const _darkPrefKey = 'pulsetrack_is_dark';

  bool _checkedPin = false;
  bool _unlocked = false;
  bool _isDark = false; // Crisp stone-ground light mode matching Talmo demo

  @override
  void initState() {
    super.initState();
    _initApp();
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
      theme: AppTheme.buildTheme(isDark: _isDark, accent: _isDark ? const Color(0xFFE0E0E0) : const Color(0xFF0A0A0A)),
      home: !_checkedPin
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (_unlocked
              ? AppShell(isDark: _isDark, onToggleTheme: _toggleTheme)
              : PinLockScreen(onUnlocked: () => setState(() => _unlocked = true))),
    );
  }
}

class AppShell extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;

  const AppShell({super.key, required this.isDark, required this.onToggleTheme});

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
        content: const Text('Все привычки, сон, тренировки, замеры тела, вода, питание и задачи будут удалены с этого устройства.'),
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
              icon: const Icon(Icons.calendar_today, size: 18),
              label: const Text('Новая задача'),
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

  Widget _roundIconBtn(PlannerColors c, IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: c.raised,
            shape: BoxShape.circle,
            border: Border.all(color: c.border),
            boxShadow: c.shadow,
          ),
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
    final isMobile = width < 760;
    final compactNav = width < 1240;
    final effectiveVertical = isMobile || _isVerticalDesktop;

    const navItems = [
      (icon: Icons.grid_view_rounded, label: 'Сегодня'),
      (icon: Icons.calendar_today_outlined, label: 'Календарь'),
      (icon: Icons.check_box_outlined, label: 'Привычки'),
      (icon: Icons.bedtime_outlined, label: 'Сон 365'),
      (icon: Icons.fitness_center, label: 'Спорт'),
      (icon: Icons.monitor_weight_outlined, label: 'Параметры'),
      (icon: Icons.bar_chart_rounded, label: 'Итоги'),
    ];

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

    // Exact Talmo Sticky Top Bar (.top)
    final topBar = Container(
      color: c.bg,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 28, vertical: 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1480),
          child: Row(
            children: [
              // Brand circular mark (Talmo style)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.pillBg, shape: BoxShape.circle),
                    child: Text('PT', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c.pillFg, letterSpacing: -0.5)),
                  ),
                  if (!isMobile) ...[
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('PulseTrack', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.ink, letterSpacing: -0.4, height: 1.05)),
                        Text('Personal OS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.muted)),
                      ],
                    ),
                  ],
                ],
              ),
              const Spacer(),

              // Center Floating Pill Nav (.tnav) on desktop/tablet
              if (!isMobile)
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: c.raised,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: c.border),
                    boxShadow: c.shadow,
                  ),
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
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutExpo,
                            height: 40,
                            padding: EdgeInsets.symmetric(horizontal: compactNav ? 12 : (active ? 16 : 13)),
                            decoration: BoxDecoration(
                              color: active ? c.pillBg : Colors.transparent,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(item.icon, size: 17, color: active ? c.pillFg : c.ink),
                                if (!compactNav) ...[
                                  const SizedBox(width: 7),
                                  Text(
                                    item.label,
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: active ? c.pillFg : c.ink),
                                  ),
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

              // Right utility cluster (42px circular buttons + "+ Новое" primary pill)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isMobile) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.raised,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: c.border),
                        boxShadow: c.shadow,
                      ),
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
                            child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.chevron_left, size: 16, color: c.ink)),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('${_monthsRu[_selectedMonth - 1].substring(0, 3)} $_selectedYear',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.ink)),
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
                            child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.chevron_right, size: 16, color: c.ink)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _roundIconBtn(
                    c,
                    widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                    widget.isDark ? 'Светлая тема' : 'Тёмная тема',
                    widget.onToggleTheme,
                  ),
                  const SizedBox(width: 8),
                  if (!isMobile) ...[
                    _roundIconBtn(
                      c,
                      _isVerticalDesktop ? Icons.stay_current_portrait : Icons.stay_current_landscape,
                      _isVerticalDesktop ? 'Горизонтально' : 'Вертикально',
                      _toggleDesktopLayout,
                    ),
                    const SizedBox(width: 8),
                  ],
                  PopupMenuButton<String>(
                    color: c.raised,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: c.raised,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.border),
                        boxShadow: c.shadow,
                      ),
                      child: Icon(Icons.more_horiz, size: 18, color: c.ink),
                    ),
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
                    itemBuilder: (_) => [
                      PopupMenuItem(enabled: false, child: Text('Масштаб: ${(_uiScale * 100).round()}% (Ctrl +/-/0)', style: TextStyle(fontSize: 12, color: c.muted))),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'notif', child: Text('Уведомления и мотивация')),
                      const PopupMenuItem(value: 'pin', child: Text('Настройка PIN-кода')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'obsidian', child: Text('Экспорт в Obsidian (.md)')),
                      const PopupMenuItem(value: 'export_ics', child: Text('Экспорт календаря (.ics)')),
                      const PopupMenuItem(value: 'import_ics', child: Text('Импорт календаря (.ics)')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'export', child: Text('Экспорт бэкапа (JSON)')),
                      const PopupMenuItem(value: 'import', child: Text('Импорт бэкапа (JSON)')),
                      const PopupMenuDivider(),
                      PopupMenuItem(value: 'delete_all', child: Text('Удалить все мои данные', style: TextStyle(color: c.bad))),
                    ],
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _openQuickAddMenu,
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(isMobile ? 'Новое' : '+ Новое'.replaceAll('+ ', '')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final mainContent = AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.025), end: Offset.zero).animate(anim),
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
            child: Column(
              children: [
                topBar,
                Expanded(child: mainContent),
              ],
            ),
          ),
          // Talmo mobile floating bottom pill dock (.tabbar)
          bottomNavigationBar: isMobile
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Container(
                    height: 60,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: c.raised,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: c.border),
                      boxShadow: c.shadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [0, 1, 2, 4, 6].map((idx) {
                        final active = _tabIndex == idx;
                        final item = navItems[idx];
                        return InkWell(
                          onTap: () => setState(() => _tabIndex = idx),
                          borderRadius: BorderRadius.circular(18),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: active ? c.pillBg : Colors.transparent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Icon(item.icon, size: 20, color: active ? c.pillFg : c.ink),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
