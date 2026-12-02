import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class FinanceStorage {
  Future<String?> read();
  Future<void> write(String value);
}

class PlatformFinanceStorage implements FinanceStorage {
  static const _key = 'dompetku_data';
  static const _secureStorage = FlutterSecureStorage();

  @override
  Future<String?> read() async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getString(_key);
    }

    final secureValue = await _secureStorage.read(key: _key);
    if (secureValue != null) return secureValue;

    final preferences = await SharedPreferences.getInstance();
    final legacyValue = preferences.getString(_key);
    if (legacyValue == null) return null;

    await _secureStorage.write(key: _key, value: legacyValue);
    await preferences.remove(_key);
    return legacyValue;
  }

  @override
  Future<void> write(String value) async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_key, value);
      return;
    }
    await _secureStorage.write(key: _key, value: value);
  }
}
