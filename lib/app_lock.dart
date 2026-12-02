import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_security_service.dart';

class AppLockGate extends ConsumerStatefulWidget {
  final Widget child;

  const AppLockGate({super.key, required this.child});

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  String? _pin;
  bool _biometricEnabled = false;
  bool _loading = true;
  bool _unlocked = false;
  String? _error;
  final _pinController = TextEditingController();

  AppSecurityService get _security => ref.read(appSecurityServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _loadLock() async {
    try {
      final pin = await _security.readPin();
      final biometricEnabled = await _security.readBiometricEnabled();
      if (!mounted) return;
      setState(() {
        _pin = pin;
        _biometricEnabled = biometricEnabled;
        _unlocked = pin == null;
        _loading = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Pengaturan keamanan tidak dapat dibaca: ${error.message}';
        _loading = false;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_pin != null && _unlocked) {
        setState(() {
          _unlocked = false;
          _pinController.clear();
          _error = null;
        });
      }
    }
  }

  Future<void> _submitPin() async {
    if (_pinController.text == _pin) {
      setState(() {
        _unlocked = true;
        _error = null;
        _pinController.clear();
      });
      return;
    }
    setState(() => _error = 'PIN tidak sesuai.');
  }

  Future<void> _authenticateBiometrically() async {
    try {
      final authenticated = await _security.authenticateBiometrically();
      if (!mounted) return;
      if (authenticated) {
        setState(() {
          _unlocked = true;
          _error = null;
        });
      } else {
        setState(() => _error = 'Verifikasi biometrik dibatalkan.');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _error = 'Biometrik gagal: ${error.message}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null && _pin == null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_error!, textAlign: TextAlign.center),
          ),
        ),
      );
    }
    if (_pin == null || _unlocked) return widget.child;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/dompetku_logo.png',
                    width: 88,
                    height: 88,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'DompetKU terkunci',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text('Masukkan PIN untuk melanjutkan.'),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 8,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onSubmitted: (_) => _submitPin(),
                    decoration: InputDecoration(
                      labelText: 'PIN',
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitPin,
                      child: const Text('Buka aplikasi'),
                    ),
                  ),
                  if (_biometricEnabled) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _authenticateBiometrically,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Gunakan biometrik'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
