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
  bool _isDark = false; // Light alabaster default matching the @10019.8 Reel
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
      setState(() => _refreshCounter++);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Данные восстановлены из бэкапа!')));
    }
  }

  Future<void> _exportObsidian() async {
    final dirPath = await FilePicker.platform.getDirectoryPath(dialogTitle: 'Выберите папку в Obsidian Vault');
    if (dirPath == null) return;
    final savedPath = await OfflineIntegrations.exportTodayToObsidian(dirPath);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Заметка сохранена: $savedPath')));
    }
  }

  Future<void> _exportIcs() async {
    final ics = await OfflineIntegrations.exportCalendarToIcs();
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Экспорт календаря (.ics)',
      fileName: 'pulsetrack-calendar.ics',
    );
    if (path != null) {
      await File(path).writeAsString(ics);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Календарь .ics сохранён!')));
      }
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

  Future<void> _openAccentPicker() async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        title: const Text('Акцентный цвет (тема)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: AppAccent.values.map((a) {
            final selected = a == widget.currentAccent;
            return ListTile(
              leading: CircleAvatar(backgroundColor: a.color, radius: 12),
              title: Text(a.label),
              trailing: selected ? Icon(Icons.check, color: a.color) : null,
              onTap: () {
                widget.onAccentChanged(a);
                Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _openQuickAddMenu() async {
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Быстрое действие', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Wrap(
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
                  label: const Text('Сон 8+ ч сегодня'),
                  onPressed: () async {
                    await DbHelper.instance.setSleepDay(todayKey, SleepLevel.green);
                    if (ctx.mounted) Navigator.pop(ctx);
                    setState(() => _refreshCounter++);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.fitness_center, size: 18),
                  label: const Text('Записать тренировку'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() => _tabIndex = 3);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.monitor_weight_outlined, size: 18),
                  label: const Text('Добавить замер тела'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() => _tabIndex = 4);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: const Text('Задача в календарь'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() => _tabIndex = 5);
                  },
                ),
              ],
            ),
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
    final accent = AppColors.dynamicAccent;

    const tabs = [
      'Сегодня',
      'Привычки',
      'Сон 365',
      'Спорт',
      'Параметры',
      'Календарь',
    ];

    Widget buildAllInOne() {
      return ListView(
        key: ValueKey('all_$_refreshCounter'),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 84),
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
      HabitsScreen(key: ValueKey('h_$_refreshCounter'), year: _selectedYear, month: _selectedMonth),
      SleepScreen(key: ValueKey('s_$_refreshCounter'), year: _selectedYear),
      WorkoutsScreen(key: ValueKey('w_$_refreshCounter'), year: _selectedYear),
      BodyMetricsScreen(key: ValueKey('b_$_refreshCounter')),
      CalendarScreen(key: ValueKey('c_$_refreshCounter'), year: _selectedYear, month: _selectedMonth),
    ];

    final topBar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bgSurface.withOpacity(0.68),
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
                  // Minimalist coral-dot + ring logo from @10019.8 Planner Reel
                  SizedBox(
                    width: 28,
                    height: 22,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(color: AppColors.coral, shape: BoxShape.circle),
                        ),
                        Positioned(
                          left: 11,
                          child: Transform.rotate(
                            angle: -0.45,
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.textSecondary.withOpacity(0.65), width: 2.2),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('PulseTrack', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                ],
              ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Instant Light / Dark theme toggle
                  IconButton(
                    tooltip: widget.isDark ? 'Светлая тема' : 'Тёмная тема',
                    icon: Icon(widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 19),
                    onPressed: widget.onToggleTheme,
                  ),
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
                  Tooltip(
                    message: 'Масштаб (Ctrl + / - / колёсико / тачпад)',
                    child: InkWell(
                      onTap: () => _setScale(1.0),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.bgDeep.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderMuted.withOpacity(0.4)),
                        ),
                        child: Text('${(_uiScale * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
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
                      if (v == 'accent') _openAccentPicker();
                      if (v == 'notif') _openNotificationSettings();
                      if (v == 'pin') _openPinSettings();
                      if (v == 'obsidian') _exportObsidian();
                      if (v == 'export_ics') _exportIcs();
                      if (v == 'import_ics') _importIcs();
                      if (v == 'export') _exportBackup();
                      if (v == 'import') _importBackup();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'accent', child: Text('Акцентный цвет (тема)')),
                      PopupMenuItem(value: 'notif', child: Text('Уведомления и мотивация')),
                      PopupMenuItem(value: 'pin', child: Text('Настройка PIN-кода')),
                      PopupMenuDivider(),
                      PopupMenuItem(value: 'obsidian', child: Text('Экспорт в Obsidian (.md)')),
                      PopupMenuItem(value: 'export_ics', child: Text('Экспорт календаря (.ics)')),
                      PopupMenuItem(value: 'import_ics', child: Text('Импорт календаря (.ics)')),
                      PopupMenuDivider(),
                      PopupMenuItem(value: 'export', child: Text('Экспорт бэкапа (JSON)')),
                      PopupMenuItem(value: 'import', child: Text('Импорт бэкапа (JSON)')),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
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
                        color: active ? AppColors.pillActiveBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: active ? AppColors.pillActiveBg : Colors.transparent),
                      ),
                      child: Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active ? AppColors.pillActiveFg : AppColors.textSecondary,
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

    // Global Keyboard Ctrl +/-/0 + Mouse Ctrl+Wheel + Windows Touchpad Pinch-to-Zoom
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: (event) {
        if (event is PointerScrollEvent && HardwareKeyboard.instance.isControlPressed) {
          _zoomBy(event.scrollDelta.dy < 0 ? 0.05 : -0.05);
        }
      },
      onPointerPanZoomStart: (_) => _pinchBaseScale = _uiScale,
      onPointerPanZoomUpdate: (event) {
        if ((event.scale - 1.0).abs() > 0.02) {
          _setScale(_pinchBaseScale * event.scale);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onScaleStart: (_) => _pinchBaseScale = _uiScale,
        onScaleUpdate: (details) {
          if (details.pointerCount >= 2 && (details.scale - 1.0).abs() > 0.02) {
            _setScale(_pinchBaseScale * details.scale);
          }
        },
        child: MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(_uiScale)),
          child: Scaffold(
            body: shellBody,
            floatingActionButton: FloatingActionButton(
              onPressed: _openQuickAddMenu,
              backgroundColor: accent,
              foregroundColor: accent.computeLuminance() > 0.5 ? const Color(0xFF0A0A0A) : Colors.white,
              tooltip: 'Быстрое действие',
              child: const Icon(Icons.add),
            ),
          ),
        ),
      ),
    );
  }
}
