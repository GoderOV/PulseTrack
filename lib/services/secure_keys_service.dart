import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure wrapper over OS keychain/keystore (Windows Credential Manager,
/// Linux libsecret, Android Keystore). Zero secrets are ever stored in Git or SQLite.
class SecureKeysService {
  static final SecureKeysService instance = SecureKeysService._();
  SecureKeysService._();

  static const _storage = FlutterSecureStorage();

  static const keyFatSecretId = 'pt_fatsecret_client_id';
  static const keyFatSecretSecret = 'pt_fatsecret_client_secret';
  static const keyGoogleCalToken = 'pt_google_calendar_token';

  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String key, String? value) async {
    try {
      final v = value?.trim() ?? '';
      if (v.isEmpty) {
        await _storage.delete(key: key);
      } else {
        await _storage.write(key: key, value: v);
      }
    } catch (_) {
      // Gracefully ignore on headless Linux without gnome-keyring
    }
  }

  Future<bool> hasKey(String key) async {
    final val = await read(key);
    return val != null && val.isNotEmpty;
  }
}
