import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/config_service.dart';
import '../../core/errors/api_exception.dart';
import '../../core/security/device_security_service.dart';
import '../../core/security/inactivity_tracker.dart';
import '../../core/security/secure_storage_service.dart';
import '../../features/auth/models/usuario.dart';
import '../../features/auth/services/auth_service.dart';

enum SessionStatus {
  initializing,
  unauthenticated,
  passwordChangeRequired,
  authenticated,
}

/// Estado global de autenticación, rol OPERARIO, cambio obligatorio de clave e inactividad.
class SessionProvider extends ChangeNotifier {
  SessionProvider({
    required AuthServicePort authService,
    required SecureStoragePort secureStorage,
    required ConfigService configService,
    DeviceSecurityService? deviceSecurity,
  })  : _authService = authService,
        _secureStorage = secureStorage,
        _configService = configService,
        _deviceSecurity = deviceSecurity ?? DeviceSecurityService() {
    _inactivityTracker = InactivityTracker(
      timeout: Duration(minutes: _configService.config.inactivityMinutes),
      onTimeout: handleInactivityTimeout,
    );
    _configService.addListener(_onConfigChanged);
  }

  static const _uuid = Uuid();

  final AuthServicePort _authService;
  final SecureStoragePort _secureStorage;
  final ConfigService _configService;
  final DeviceSecurityService _deviceSecurity;
  late final InactivityTracker _inactivityTracker;

  SessionStatus _status = SessionStatus.initializing;
  Usuario? _usuario;
  bool _loading = false;
  String? _errorMessage;
  Map<String, List<String>> _fieldErrors = const {};
  String? _noticeMessage;

  SessionStatus get status => _status;
  Usuario? get usuario => _usuario;
  bool get isLoading => _loading;
  bool get isAuthenticated => _status == SessionStatus.authenticated;
  bool get requiresPasswordChange =>
      _status == SessionStatus.passwordChangeRequired;
  String? get errorMessage => _errorMessage;
  Map<String, List<String>> get fieldErrors => _fieldErrors;
  String? get noticeMessage => _noticeMessage;
  InactivityTracker get inactivityTracker => _inactivityTracker;

  void _onConfigChanged() {
    _inactivityTracker.updateTimeout(
      Duration(minutes: _configService.config.inactivityMinutes),
    );
  }

  Future<void> initialize() async {
    _status = SessionStatus.initializing;
    notifyListeners();

    final token = await _secureStorage.readToken();
    if (token == null || token.isEmpty) {
      await _setUnauthenticated();
      return;
    }

    try {
      final user = await _authService.me();
      if (!user.esOperario) {
        await _secureStorage.deleteToken();
        await _setUnauthenticated(
          notice: 'Su rol no tiene acceso a la aplicación móvil.',
        );
        return;
      }
      _applyAuthenticatedUser(user);
    } on ApiException catch (e) {
      if (e.isPasswordTemporal) {
        _usuario = _usuario;
        _status = SessionStatus.passwordChangeRequired;
        _inactivityTracker.start();
        await _deviceSecurity.setFlagSecure(true);
        notifyListeners();
        return;
      }
      if (e.isUnauthorized || e.isForbidden) {
        await _secureStorage.deleteToken();
        await _setUnauthenticated(notice: e.mensaje);
        return;
      }
      // Si hay fallo de red al arranque y existe token guardado, pedimos reingreso seguro
      // o dejamos intentar al usuario sin mostrar datos inventados.
      await _secureStorage.deleteToken();
      await _setUnauthenticated(notice: e.mensaje);
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _loading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    _noticeMessage = null;
    notifyListeners();

    try {
      final res = await _authService.login(
        email: email,
        password: password,
        dispositivo: _configService.config.deviceName,
      );

      if (!res.usuario.esOperario) {
        _errorMessage = 'Su rol no tiene acceso a la aplicación móvil.';
        _loading = false;
        notifyListeners();
        return false;
      }

      await _secureStorage.writeToken(res.token);
      _applyAuthenticatedUser(res.usuario);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.mensaje;
      _fieldErrors = e.errores;
      notifyListeners();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String passwordActual,
    required String password,
    required String passwordConfirmation,
    String? idempotencyKey,
  }) async {
    _loading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final updated = await _authService.cambiarPassword(
        passwordActual: passwordActual,
        password: password,
        passwordConfirmation: passwordConfirmation,
        idempotencyKey: key,
      );
      _applyAuthenticatedUser(updated);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.mensaje;
      _fieldErrors = e.errores;
      notifyListeners();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> logout({String? notice}) async {
    _loading = true;
    notifyListeners();
    try {
      await _authService.logout();
    } catch (_) {
      // Incluso si falla la red o el token ya expiró, limpiamos la sesión local.
    } finally {
      await _secureStorage.deleteToken();
      _loading = false;
      await _setUnauthenticated(notice: notice);
    }
  }

  Future<void> handleUnauthorized() async {
    if (_status == SessionStatus.unauthenticated) return;
    await _secureStorage.deleteToken();
    await _setUnauthenticated(
      notice: 'Su sesión expiró o fue revocada. Inicie sesión nuevamente.',
    );
  }

  void handlePasswordTemporal() {
    if (_status == SessionStatus.passwordChangeRequired) return;
    _status = SessionStatus.passwordChangeRequired;
    _noticeMessage = 'Debe cambiar su contraseña temporal antes de continuar.';
    notifyListeners();
  }

  void handleForbidden(String message) {
    _noticeMessage = message;
    notifyListeners();
  }

  Future<void> handleInactivityTimeout() async {
    if (_status == SessionStatus.unauthenticated) return;
    await logout(
      notice:
          'Sesión cerrada por inactividad (${_configService.config.inactivityMinutes} min).',
    );
  }

  void clearMessages() {
    _errorMessage = null;
    _fieldErrors = const {};
    _noticeMessage = null;
    notifyListeners();
  }

  void _applyAuthenticatedUser(Usuario user) {
    _usuario = user;
    _errorMessage = null;
    _fieldErrors = const {};
    _noticeMessage = null;
    _status = user.debeCambiarPassword
        ? SessionStatus.passwordChangeRequired
        : SessionStatus.authenticated;
    _inactivityTracker.start();
    _deviceSecurity.setFlagSecure(true);
    notifyListeners();
  }

  Future<void> _setUnauthenticated({String? notice}) async {
    _usuario = null;
    _status = SessionStatus.unauthenticated;
    _errorMessage = null;
    _fieldErrors = const {};
    _noticeMessage = notice;
    _inactivityTracker.stop();
    await _deviceSecurity.setFlagSecure(false);
    notifyListeners();
  }

  @override
  void dispose() {
    _configService.removeListener(_onConfigChanged);
    _inactivityTracker.dispose();
    super.dispose();
  }
}
