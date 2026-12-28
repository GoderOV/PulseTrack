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
    return Scaffold(
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderMuted.withOpacity(0.4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 36, color: AppColors.accentBlue),
              const SizedBox(height: 12),
              const Text('PulseTrack заблокирован', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                onSubmitted: (_) => _check(),
                decoration: InputDecoration(labelText: 'Введите PIN-код', errorText: _error),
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
