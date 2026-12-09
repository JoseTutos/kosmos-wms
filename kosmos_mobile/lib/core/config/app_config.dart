import 'package:flutter/foundation.dart';

/// Configuración técnica persistente de la terminal móvil.
@immutable
class AppConfig {
  const AppConfig({
    required this.baseUrl,
    required this.printerIp,
    required this.printerPort,
    required this.deviceName,
    required this.inactivityMinutes,
    this.caCertificatePem,
  });

  static const String defaultBaseUrl = 'https://kosmos.local';
  static const String defaultPrinterIp = '192.168.1.50';
  static const int defaultPrinterPort = 9100;
  static const String defaultDeviceName = 'Terminal Android Kosmos';
  static const int defaultInactivityMinutes = 15;
  static const String defaultTechnicalPin = '2026';

  final String baseUrl;
  final String printerIp;
  final int printerPort;
  final String deviceName;
  final int inactivityMinutes;
  final String? caCertificatePem;

  /// Normaliza la URL base sin barra final ni sufijo `/api/v1`.
  String get normalizedBaseUrl {
    var url = baseUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.endsWith('/api/v1')) {
      url = url.substring(0, url.length - 7);
    }
    return url;
  }

  String get apiBaseUrl => '$normalizedBaseUrl/api/v1';

  AppConfig copyWith({
    String? baseUrl,
    String? printerIp,
    int? printerPort,
    String? deviceName,
    int? inactivityMinutes,
    String? caCertificatePem,
    bool clearCaCertificate = false,
  }) {
    return AppConfig(
      baseUrl: baseUrl ?? this.baseUrl,
      printerIp: printerIp ?? this.printerIp,
      printerPort: printerPort ?? this.printerPort,
      deviceName: deviceName ?? this.deviceName,
      inactivityMinutes: inactivityMinutes ?? this.inactivityMinutes,
      caCertificatePem:
          clearCaCertificate ? null : (caCertificatePem ?? this.caCertificatePem),
    );
  }
}
