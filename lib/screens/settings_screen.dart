import 'package:flutter/material.dart';
import '../services/ai_coach_service.dart';
import '../services/health_calculator.dart';
import '../services/notification_service.dart';
import '../services/nutrition_service.dart';
import '../services/secure_keys_service.dart';
import '../theme/app_theme.dart';
import '../widgets/info_button.dart';
import '../widgets/pin_gate.dart';
import '../widgets/talmo_ui.dart';

class SettingsScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  final bool isVerticalDesktop;
  final VoidCallback onToggleDesktopLayout;
  final double uiScale;
  final ValueChanged<double> onScaleChange;
  final VoidCallback onExportObsidian;
  final VoidCallback onExportIcs;
  final VoidCallback onImportIcs;
  final VoidCallback onExportBackup;
  final VoidCallback onImportBackup;
  final VoidCallback onDeleteAllData;
  final VoidCallback onProfileUpdated;

  const SettingsScreen({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
    required this.isVerticalDesktop,
    required this.onToggleDesktopLayout,
    required this.uiScale,
    required this.onScaleChange,
    required this.onExportObsidian,
    required this.onExportIcs,
    required this.onImportIcs,
    required this.onExportBackup,
    required this.onImportBackup,
    required this.onDeleteAllData,
    required this.onProfileUpdated,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  NotificationConfig _notifCfg = const NotificationConfig();
  UserProfileSettings _profile = const UserProfileSettings();
  bool _onlineFoods = false;
  bool _cloudAiEnabled = false;
  bool _hasPin = false;
  bool _windowsToastOk = true;
  String? _testStatus;

  final _fatSecretIdCtrl = TextEditingController();
  final _fatSecretSecretCtrl = TextEditingController();
  final _geminiKeyCtrl = TextEditingController();
  final _waterCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _stepsCtrl = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _fatSecretIdCtrl.dispose();
    _fatSecretSecretCtrl.dispose();
    _geminiKeyCtrl.dispose();
    _waterCtrl.dispose();
    _nameCtrl.dispose();
    _stepsCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cfg = await NotificationService.instance.getConfig();
    final prof = await UserProfileSettings.load();
    final off = await NutritionService.instance.isOnlineLookupEnabled();
    final aiOn = await AiCoachService.instance.isCloudAiEnabled();
    final hasPin = await PinService.hasPin();
    final winToast = await NotificationService.instance.isWindowsToastGloballyEnabled();
    final fsId = await SecureKeysService.instance.read(SecureKeysService.keyFatSecretId);
    final fsSec = await SecureKeysService.instance.read(SecureKeysService.keyFatSecretSecret);
    final gemKey = await SecureKeysService.instance.read(AiCoachService.keyGeminiApi);
    if (!mounted) return;
    setState(() {
      _notifCfg = cfg;
      _profile = prof;
      _waterCtrl.text = prof.waterGoalMl.toString();
      _stepsCtrl.text = prof.stepsGoal.toString();
      _nameCtrl.text = prof.displayName;
      _onlineFoods = off;
      _cloudAiEnabled = aiOn;
      _hasPin = hasPin;
      _windowsToastOk = winToast;
      _fatSecretIdCtrl.text = fsId ?? '';
      _fatSecretSecretCtrl.text = fsSec ?? '';
      _geminiKeyCtrl.text = gemKey ?? '';
      _loading = false;
    });
  }

  Future<void> _updateNotif(NotificationConfig next) async {
    await NotificationService.instance.saveConfig(next, requestOsPermission: next.enabled);
    setState(() => _notifCfg = next);
  }

  Future<void> _openPinDialog() async {
    final ctrl = TextEditingController();
    final c = PlannerColors.of(context);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Локальный PIN-код', style: TextStyle(color: c.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_hasPin ? 'PIN-код включён.' : 'PIN-код отключён. Задайте новый для защиты входа.', style: TextStyle(color: c.muted)),
            const SizedBox(height: 12),
            TextField(controller: ctrl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Новый PIN-код')),
          ],
        ),
        actions: [
          if (_hasPin)
            TextButton(
              onPressed: () async {
                await PinService.setPin(null);
                setState(() => _hasPin = false);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Отключить PIN'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isNotEmpty) {
                await PinService.setPin(ctrl.text.trim());
                setState(() => _hasPin = true);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final c = PlannerColors.of(context);
    final narrow = MediaQuery.of(context).size.width < 820;

    return ListView(
      padding: EdgeInsets.fromLTRB(narrow ? 14 : 26, 12, narrow ? 14 : 26, 36),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TalmoPageHeader(
                  title: 'Настройки',
                  subtitle: 'Уведомления, цели, оформление, приватность, интеграции и резервные копии',
                  infoButton: const InfoIconButton(
                    title: 'Настройки PulseTrack',
                    summary: 'Все параметры приложения собраны в одном месте: от частоты уведомлений до целей воды и ключей опциональных API.',
                    howToUse: [
                      'Уведомления на Windows срабатывают по вашему интервалу (пока приложение запущено) и всегда дублируются встроенным баннером внутри окна.',
                      'Любые API-ключи (если вы решите их добавить) хранятся ТОЛЬКО в системном хранилище ОС (Credential Manager / libsecret / Android Keystore) и никогда не попадают в GitHub.',
                    ],
                  ),
                ),

                // 1. Notifications
                _sectionCard(
                  c,
                  title: 'Уведомления и расписание',
                  icon: Icons.notifications_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!_windowsToastOk)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: c.badSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.bad.withValues(alpha: 0.45))),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('В самой Windows сейчас отключены всплывающие уведомления (ToastEnabled = 0).', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.bad)),
                              const SizedBox(height: 6),
                              OutlinedButton.icon(
                                onPressed: () => NotificationService.instance.openWindowsNotificationSettings(),
                                icon: const Icon(Icons.open_in_new, size: 15),
                                label: const Text('Открыть параметры уведомлений Windows'),
                              ),
                            ],
                          ),
                        ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Включить локальные уведомления', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                        subtitle: Text('Напоминают проверить привычки, воду, сон и календарь', style: TextStyle(color: c.muted, fontSize: 12)),
                        value: _notifCfg.enabled,
                        onChanged: (v) => _updateNotif(NotificationConfig(
                          enabled: v,
                          motivationEnabled: _notifCfg.motivationEnabled,
                          intervalHours: _notifCfg.intervalHours,
                          startHour: _notifCfg.startHour,
                          endHour: _notifCfg.endHour,
                        )),
                      ),
                      const SizedBox(height: 8),
                      Text('Периодичность:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.ink)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [1, 2, 3, 4, 6, 8, 12, 24].map((h) {
                          return ChoiceChip(
                            label: Text(h == 24 ? '1 раз в день' : 'Каждые $h ч'),
                            selected: _notifCfg.intervalHours == h,
                            onSelected: (_) => _updateNotif(NotificationConfig(
                              enabled: _notifCfg.enabled,
                              motivationEnabled: _notifCfg.motivationEnabled,
                              intervalHours: h,
                              startHour: _notifCfg.startHour,
                              endHour: _notifCfg.endHour,
                            )),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Text('Активные часы: с ${_notifCfg.startHour}:00 до ${_notifCfg.endHour}:00', style: TextStyle(fontSize: 12.5, color: c.ink)),
                      RangeSlider(
                        values: RangeValues(_notifCfg.startHour.toDouble(), _notifCfg.endHour.toDouble()),
                        min: 6,
                        max: 23,
                        divisions: 17,
                        onChanged: (r) => setState(() => _notifCfg = NotificationConfig(
                              enabled: _notifCfg.enabled,
                              motivationEnabled: _notifCfg.motivationEnabled,
                              intervalHours: _notifCfg.intervalHours,
                              startHour: r.start.round(),
                              endHour: r.end.round(),
                            )),
                        onChangeEnd: (_) => _updateNotif(_notifCfg),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Мотивационные заметки', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                        subtitle: Text('Чередовать чек-ины с короткими фразами для дисциплины', style: TextStyle(color: c.muted, fontSize: 12)),
                        value: _notifCfg.motivationEnabled,
                        onChanged: (v) => _updateNotif(NotificationConfig(
                          enabled: _notifCfg.enabled,
                          motivationEnabled: v,
                          intervalHours: _notifCfg.intervalHours,
                          startHour: _notifCfg.startHour,
                          endHour: _notifCfg.endHour,
                        )),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              final status = await NotificationService.instance.sendTestMotivation();
                              if (mounted) setState(() => _testStatus = status);
                            },
                            icon: const Icon(Icons.notifications_active_outlined, size: 17),
                            label: const Text('Проверить уведомление сейчас'),
                          ),
                          if (_testStatus != null)
                            Text(_testStatus!, style: TextStyle(fontSize: 12, color: c.good, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Appearance & Personal Goals
                _sectionCard(
                  c,
                  title: 'Внешний вид и личные цели',
                  icon: Icons.tune_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Тёмная тема', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                        value: widget.isDark,
                        onChanged: (_) => widget.onToggleTheme(),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Вертикальный режим окна (Desktop)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                        subtitle: Text('Изменяет реальный размер окна Windows/Linux под вертикальный формат', style: TextStyle(color: c.muted, fontSize: 12)),
                        value: widget.isVerticalDesktop,
                        onChanged: (_) => widget.onToggleDesktopLayout(),
                      ),
                      const SizedBox(height: 8),
                      Text('Масштаб интерфейса: ${(widget.uiScale * 100).round()}% (Ctrl + +/-/0 или тачпад)', style: TextStyle(fontSize: 12.5, color: c.ink)),
                      Slider(
                        value: widget.uiScale,
                        min: 0.75,
                        max: 1.45,
                        divisions: 14,
                        onChanged: widget.onScaleChange,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Боковая панель вместо верхнего меню (Desktop)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                        subtitle: Text('Сворачиваемый левый сайдбар из жидкого стекла', style: TextStyle(color: c.muted, fontSize: 12)),
                        value: _profile.useSidebarNav,
                        onChanged: (v) async {
                          final next = _profile.copyWith(useSidebarNav: v);
                          await next.save();
                          setState(() => _profile = next);
                          widget.onProfileUpdated();
                        },
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 190,
                            child: TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Ваше имя', isDense: true)),
                          ),
                          SizedBox(
                            width: 160,
                            child: TextField(controller: _waterCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Цель воды (мл)', isDense: true)),
                          ),
                          SizedBox(
                            width: 160,
                            child: TextField(controller: _stepsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Цель шагов', isDense: true)),
                          ),
                          FilledButton(
                            onPressed: () async {
                              final w = (int.tryParse(_waterCtrl.text.trim()) ?? 2500).clamp(500, 8000);
                              final st = (int.tryParse(_stepsCtrl.text.trim()) ?? 10000).clamp(1000, 50000);
                              final next = _profile.copyWith(displayName: _nameCtrl.text.trim(), waterGoalMl: w, stepsGoal: st);
                              await next.save();
                              setState(() => _profile = next);
                              widget.onProfileUpdated();
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Личные цели сохранены!')));
                            },
                            child: const Text('Сохранить профиль'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. Optional Integrations & Keys
                _sectionCard(
                  c,
                  title: 'Интеграции и опциональные API (100% opt-in)',
                  icon: Icons.hub_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Поиск продуктов Open Food Facts', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                        subtitle: Text('Бесплатная открытая база штрихкодов без API-ключей. Найденное кэшируется локально.', style: TextStyle(color: c.muted, fontSize: 12)),
                        value: _onlineFoods,
                        onChanged: (v) async {
                          await NutritionService.instance.setOnlineLookupEnabled(v);
                          setState(() => _onlineFoods = v);
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Облачный ИИ-коуч (Gemini API, свой ключ)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                        subtitle: Text('По умолчанию работает офлайн-анализ. Включите, если хотите чат с Gemini по своему ключу.', style: TextStyle(color: c.muted, fontSize: 12)),
                        value: _cloudAiEnabled,
                        onChanged: (v) async {
                          await AiCoachService.instance.setCloudAiEnabled(v);
                          setState(() => _cloudAiEnabled = v);
                        },
                      ),
                      const SizedBox(height: 6),
                      TextField(controller: _geminiKeyCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Gemini API Key (хранится в Keychain ОС)', isDense: true)),
                      const Divider(height: 22),
                      Text('Опциональные ключи FatSecret (хранятся только в системном хранилище ОС):', style: TextStyle(fontSize: 12.2, color: c.muted)),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: TextField(controller: _fatSecretIdCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'FatSecret Client ID', isDense: true))),
                        const SizedBox(width: 10),
                        Expanded(child: TextField(controller: _fatSecretSecretCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'FatSecret Client Secret', isDense: true))),
                      ]),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await SecureKeysService.instance.write(AiCoachService.keyGeminiApi, _geminiKeyCtrl.text);
                          await SecureKeysService.instance.write(SecureKeysService.keyFatSecretId, _fatSecretIdCtrl.text);
                          await SecureKeysService.instance.write(SecureKeysService.keyFatSecretSecret, _fatSecretSecretCtrl.text);
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ключи сохранены в защищённом хранилище ОС')));
                        },
                        icon: const Icon(Icons.key_outlined, size: 16),
                        label: const Text('Сохранить в Keychain / Credential Manager'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 4. Security & Data
                _sectionCard(
                  c,
                  title: 'Безопасность, бэкапы и экспорт',
                  icon: Icons.shield_outlined,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(onPressed: _openPinDialog, icon: const Icon(Icons.lock_outline, size: 16), label: Text(_hasPin ? 'PIN-код: ВКЛ' : 'Настроить PIN-код')),
                      OutlinedButton.icon(onPressed: widget.onExportObsidian, icon: const Icon(Icons.description_outlined, size: 16), label: const Text('Экспорт в Obsidian (.md)')),
                      OutlinedButton.icon(onPressed: widget.onExportIcs, icon: const Icon(Icons.event_note_outlined, size: 16), label: const Text('Экспорт календаря (.ics)')),
                      OutlinedButton.icon(onPressed: widget.onImportIcs, icon: const Icon(Icons.download_outlined, size: 16), label: const Text('Импорт .ics (Google Calendar)')),
                      OutlinedButton.icon(onPressed: widget.onExportBackup, icon: const Icon(Icons.save_alt, size: 16), label: const Text('Бэкап (JSON)')),
                      OutlinedButton.icon(onPressed: widget.onImportBackup, icon: const Icon(Icons.restore, size: 16), label: const Text('Восстановить (JSON)')),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: c.bad, side: BorderSide(color: c.bad.withOpacity(0.5))),
                        onPressed: widget.onDeleteAllData,
                        icon: const Icon(Icons.delete_forever_outlined, size: 16),
                        label: const Text('Удалить все данные'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 5. About & Disclaimer
                _sectionCard(
                  c,
                  title: 'О приложении PulseTrack v2.0.0',
                  icon: Icons.info_outline,
                  child: Text(
                    'Лицензия: MIT (Open Source). Все пользовательские данные хранятся локально в SQLite (pulsetrack.db) без телеметрии, трекеров и скрытой отправки в сеть.\n\n'
                    'Дисклеймер: расчёты ИМТ, TDEE и КБЖУ основаны на открытых формулах (Mifflin–St Jeor 1990, ВОЗ, ISSN 2017) и носят рекомендательный характер, не заменяя консультацию врача.',
                    style: TextStyle(fontSize: 12.6, color: c.muted, height: 1.48),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionCard(PlannerColors c, {required String title, required IconData icon, required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: c.card(radius: 24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: c.ink),
              const SizedBox(width: 9),
              Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
