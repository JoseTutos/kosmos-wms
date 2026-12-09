import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Controla protecciones nativas del dispositivo Android (FLAG_SECURE y modo kiosco autorizado).
class DeviceSecurityService {
  static const MethodChannel _channel = MethodChannel('kosmos/security');

  bool _flagSecureEnabled = false;
  bool get flagSecureEnabled => _flagSecureEnabled;

  Future<void> setFlagSecure(bool enabled) async {
    _flagSecureEnabled = enabled;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<bool>('setFlagSecure', {'enabled': enabled});
    } catch (_) {
      // En pruebas unitarias o plataformas sin canal nativo se ignora de forma segura.
    }
  }

  Future<bool> startKioskLockTask() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('startLockTask') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> stopKioskLockTask() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('stopLockTask') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isInLockTaskMode() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('isInLockTaskMode') ?? false;
    } catch (_) {
      return false;
    }
  }
}
