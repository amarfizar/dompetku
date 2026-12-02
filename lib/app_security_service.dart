import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class AppSecurityService {
  AppSecurityService({
    FlutterSecureStorage? storage,
    LocalAuthentication? authentication,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _authentication = authentication ?? LocalAuthentication();

  static const _pinKey = 'dompetku_app_pin';
  static const _biometricKey = 'dompetku_biometric_enabled';
  final FlutterSecureStorage _storage;
  final LocalAuthentication _authentication;

  Future<String?> readPin() => _storage.read(key: _pinKey);

  Future<bool> readBiometricEnabled() async =>
      await _storage.read(key: _biometricKey) == 'true';

  Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
      throw ArgumentError('PIN harus terdiri dari 4 sampai 8 angka.');
    }
    await _storage.write(key: _pinKey, value: pin);
  }

  Future<void> clearPin() async {
    await _storage.delete(key: _pinKey);
    await _storage.delete(key: _biometricKey);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !await canAuthenticateBiometrically()) {
      throw StateError('Perangkat tidak memiliki biometrik yang siap dipakai.');
    }
    await _storage.write(key: _biometricKey, value: enabled.toString());
  }

  Future<bool> canAuthenticateBiometrically() async {
    final supported = await _authentication.isDeviceSupported();
    final canCheck = await _authentication.canCheckBiometrics;
    return supported && canCheck;
  }

  Future<bool> authenticateBiometrically() => _authentication.authenticate(
    localizedReason: 'Verifikasi untuk membuka DompetKU',
    options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
  );
}

final appSecurityServiceProvider = Provider<AppSecurityService>(
  (ref) => AppSecurityService(),
);
