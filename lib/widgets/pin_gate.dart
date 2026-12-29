import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';

class PinService {
  static const _pinHashKey = 'pulsetrack_pin_hash';

  static String _hash(String pin) => sha256.convert(utf8.encode(pin)).toString();

  static Future<bool> hasPin() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_pinHashKey) ?? '').isNotEmpty;
  }

  static Future<void> setPin(String? pin) async {
    final prefs = await SharedPreferences.getInstance();
    if (pin == null || pin.isEmpty) {
      await prefs.remove(_pinHashKey);
    } else {
      await prefs.setString(_pinHashKey, _hash(pin));
    }
  }

  static Future<bool> verifyPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_pinHashKey);
    if (saved == null || saved.isEmpty) return true;
    return saved == _hash(pin);
  }
}

class PinLockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const PinLockScreen({super.key, required this.onUnlocked});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final _ctrl = TextEditingController();
  String? _error;

  Future<void> _check() async {
    final ok = await PinService.verifyPin(_ctrl.text.trim());
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() => _error = 'Неверный PIN-код');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(26),
          decoration: c.card(radius: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: c.pillBg, shape: BoxShape.circle),
                child: Icon(Icons.lock_outline, size: 26, color: c.pillFg),
              ),
              const SizedBox(height: 14),
              Text('PulseTrack заблокирован', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink)),
              const SizedBox(height: 6),
              Text('Введите локальный PIN-код для доступа к данным', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.muted)),
              const SizedBox(height: 18),
              TextField(
                controller: _ctrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                onSubmitted: (_) => _check(),
                decoration: InputDecoration(labelText: 'PIN-код', errorText: _error),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _check, child: const Text('Войти')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
