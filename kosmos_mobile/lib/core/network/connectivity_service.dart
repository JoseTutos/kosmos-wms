import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Verifica conectividad real con el servidor Kosmos WMS.
/// No asume conexión solo por estar en Wi-Fi: exige respuesta efectiva del servidor.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService({
    Connectivity? connectivity,
    Future<bool> Function()? serverProbe,
  })  : _connectivity = connectivity ?? Connectivity(),
        _serverProbe = serverProbe;

  final Connectivity _connectivity;
  Future<bool> Function()? _serverProbe;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _periodicTimer;

  bool _hasNetworkInterface = true;
  bool _isServerReachable = true;
  bool _checking = false;
  DateTime? _lastCheckedAt;
  String? _lastError;

  bool get hasNetworkInterface => _hasNetworkInterface;
  bool get isServerReachable => _isServerReachable;
  bool get isOnline => _hasNetworkInterface && _isServerReachable;
  bool get checking => _checking;
  DateTime? get lastCheckedAt => _lastCheckedAt;
  String? get lastError => _lastError;

  void attachServerProbe(Future<bool> Function() probe) {
    _serverProbe = probe;
  }

  Future<void> start() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _hasNetworkInterface = _anyConnected(results);
    } catch (_) {
      _hasNetworkInterface = true;
    }

    _subscription ??= _connectivity.onConnectivityChanged.listen((results) {
      final connected = _anyConnected(results);
      if (_hasNetworkInterface != connected) {
        _hasNetworkInterface = connected;
        if (!connected) {
          _isServerReachable = false;
        }
        notifyListeners();
      }
      if (connected) {
        checkNow();
      }
    });

    _periodicTimer ??= Timer.periodic(const Duration(seconds: 20), (_) {
      checkNow();
    });

    await checkNow();
  }

  Future<bool> checkNow() async {
    if (_checking) return isOnline;
    _checking = true;
    try {
      try {
        final results = await _connectivity.checkConnectivity();
        _hasNetworkInterface = _anyConnected(results);
      } catch (_) {
        // En entornos sin plugin (ej. tests), delegamos al probe.
      }

      if (!_hasNetworkInterface) {
        _isServerReachable = false;
        _lastError = 'Sin interfaz de red activa.';
        _lastCheckedAt = DateTime.now();
        notifyListeners();
        return false;
      }

      if (_serverProbe != null) {
        final ok = await _serverProbe!();
        _isServerReachable = ok;
        _lastError = ok ? null : 'El servidor no responde.';
      } else {
        _isServerReachable = true;
        _lastError = null;
      }
      _lastCheckedAt = DateTime.now();
      notifyListeners();
      return isOnline;
    } finally {
      _checking = false;
    }
  }

  /// Actualiza el estado tras observar una respuesta exitosa o un fallo de red real en Dio.
  void reportServerReachable(bool reachable, {String? error}) {
    final changed = _isServerReachable != reachable || _lastError != error;
    _isServerReachable = reachable;
    _lastError = reachable ? null : error;
    _lastCheckedAt = DateTime.now();
    if (changed) {
      notifyListeners();
    }
  }

  /// Probe HTTP directo contra `/up` (healthcheck de Laravel 13) con timeout corto.
  static Future<bool> defaultProbe(Dio dio, String normalizedBaseUrl) async {
    try {
      final res = await dio.get<dynamic>(
        '$normalizedBaseUrl/up',
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          validateStatus: (s) => s != null && s < 500,
          extra: const {'skipAuth': true, 'skipRetry': true},
        ),
      );
      return res.statusCode != null && res.statusCode! < 500;
    } catch (_) {
      return false;
    }
  }

  bool _anyConnected(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((r) => r != ConnectivityResult.none);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _periodicTimer?.cancel();
    super.dispose();
  }
}
