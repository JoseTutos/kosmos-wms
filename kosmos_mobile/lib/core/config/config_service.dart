import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../security/secure_storage_service.dart';
import 'app_config.dart';

/// Gestiona la configuración técnica (URL, impresora ZPL, nombre de terminal, inactividad, CA pública y PIN).
class ConfigService extends ChangeNotifier {
  ConfigService({
    required SecureStoragePort secureStorage,
    SharedPreferences? preferences,
    AppConfig? initialConfig,
  })  : _secureStorage = secureStorage,
        _prefs = preferences,
        _config = initialConfig ??
            const AppConfig(
              baseUrl: AppConfig.defaultBaseUrl,
              printerIp: AppConfig.defaultPrinterIp,
              printerPort: AppConfig.defaultPrinterPort,
              deviceName: AppConfig.defaultDeviceName,
              inactivityMinutes: AppConfig.defaultInactivityMinutes,
            );

  static const _keyBaseUrl = 'kosmos_server_base_url';
  static const _keyPrinterIp = 'kosmos_printer_ip';
  static const _keyPrinterPort = 'kosmos_printer_port';
  static const _keyDeviceName = 'kosmos_device_name';
  static const _keyInactivityMinutes = 'kosmos_inactivity_minutes';

  final SecureStoragePort _secureStorage;
  SharedPreferences? _prefs;
  AppConfig _config;
  bool _loaded = false;

  AppConfig get config => _config;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final caPem = await _secureStorage.readCaPem();

    _config = AppConfig(
      baseUrl: _prefs?.getString(_keyBaseUrl) ?? AppConfig.defaultBaseUrl,
      printerIp: _prefs?.getString(_keyPrinterIp) ?? AppConfig.defaultPrinterIp,
      printerPort: _prefs?.getInt(_keyPrinterPort) ?? AppConfig.defaultPrinterPort,
      deviceName:
          _prefs?.getString(_keyDeviceName) ?? AppConfig.defaultDeviceName,
      inactivityMinutes: _prefs?.getInt(_keyInactivityMinutes) ??
          AppConfig.defaultInactivityMinutes,
      caCertificatePem: caPem,
    );
    _loaded = true;
    notifyListeners();
  }

  Future<bool> verifyPin(String inputPin) async {
    final stored = await _secureStorage.readTechnicalPin();
    final expected =
        (stored == null || stored.isEmpty) ? AppConfig.defaultTechnicalPin : stored;
    return inputPin.trim() == expected;
  }

  Future<void> updatePin(String newPin) async {
    await _secureStorage.writeTechnicalPin(newPin.trim());
  }

  Future<void> saveConfig(AppConfig next) async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(_keyBaseUrl, next.normalizedBaseUrl);
    await _prefs!.setString(_keyPrinterIp, next.printerIp.trim());
    await _prefs!.setInt(_keyPrinterPort, next.printerPort);
    await _prefs!.setString(_keyDeviceName, next.deviceName.trim());
    await _prefs!.setInt(_keyInactivityMinutes, next.inactivityMinutes);
    await _secureStorage.writeCaPem(next.caCertificatePem);

    _config = next.copyWith(baseUrl: next.normalizedBaseUrl);
    notifyListeners();
  }
}
