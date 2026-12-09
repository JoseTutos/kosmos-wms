import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kosmos_mobile/core/config/app_config.dart';
import 'package:kosmos_mobile/core/config/config_service.dart';
import 'package:kosmos_mobile/core/network/connectivity_service.dart';
import 'package:kosmos_mobile/core/security/secure_storage_service.dart';
import 'package:kosmos_mobile/features/auth/models/usuario.dart';
import 'package:kosmos_mobile/features/auth/pages/login_page.dart';
import 'package:kosmos_mobile/features/auth/services/auth_service.dart';
import 'package:kosmos_mobile/shared/providers/session_provider.dart';

class _FakeSecureStorage implements SecureStoragePort {
  final Map<String, String> _values = {};

  @override
  Future<void> deleteToken() async => _values.remove('token');

  @override
  Future<String?> readToken() async => _values['token'];

  @override
  Future<void> writeToken(String token) async => _values['token'] = token;

  @override
  Future<String?> readTechnicalPin() async => _values['pin'];

  @override
  Future<void> writeTechnicalPin(String pin) async => _values['pin'] = pin;

  @override
  Future<String?> readCaPem() async => _values['ca'];

  @override
  Future<void> writeCaPem(String? pem) async {
    if (pem == null) {
      _values.remove('ca');
    } else {
      _values['ca'] = pem;
    }
  }
}

class _FakeAuthService implements AuthServicePort {
  @override
  Future<LoginResultado> login({
    required String email,
    required String password,
    required String dispositivo,
  }) async {
    return LoginResultado(
      token: 'test-token',
      tipo: 'Bearer',
      usuario: Usuario(
        id: 1,
        nombre: 'Operario Prueba',
        email: email,
        rol: 'OPERARIO',
        debeCambiarPassword: false,
      ),
    );
  }

  @override
  Future<Usuario> me() async => throw UnimplementedError();

  @override
  Future<Usuario> cambiarPassword({
    required String passwordActual,
    required String password,
    required String passwordConfirmation,
    String? idempotencyKey,
  }) async => throw UnimplementedError();

  @override
  Future<void> logout() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Muestra la vista de inicio de sesion', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = _FakeSecureStorage();
    final config = ConfigService(
      secureStorage: storage,
      initialConfig: const AppConfig(
        baseUrl: 'https://test.local',
        printerIp: AppConfig.defaultPrinterIp,
        printerPort: AppConfig.defaultPrinterPort,
        deviceName: 'Test',
        inactivityMinutes: 15,
      ),
    );
    final connectivity = ConnectivityService(serverProbe: () async => true);
    final session = SessionProvider(
      authService: _FakeAuthService(),
      secureStorage: storage,
      configService: config,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ConfigService>.value(value: config),
          ChangeNotifierProvider<ConnectivityService>.value(
            value: connectivity,
          ),
          ChangeNotifierProvider<SessionProvider>.value(value: session),
        ],
        child: const MaterialApp(home: LoginPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Usuario o correo'), findsOneWidget);
  });

  testWidgets('Abre configuracion tecnica despues de validar el PIN', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = _FakeSecureStorage();
    final config = ConfigService(
      secureStorage: storage,
      initialConfig: const AppConfig(
        baseUrl: 'https://test.local',
        printerIp: AppConfig.defaultPrinterIp,
        printerPort: AppConfig.defaultPrinterPort,
        deviceName: 'Test',
        inactivityMinutes: 15,
      ),
    );
    final connectivity = ConnectivityService(serverProbe: () async => true);
    final session = SessionProvider(
      authService: _FakeAuthService(),
      secureStorage: storage,
      configService: config,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ConfigService>.value(value: config),
          ChangeNotifierProvider<ConnectivityService>.value(
            value: connectivity,
          ),
          ChangeNotifierProvider<SessionProvider>.value(value: session),
        ],
        child: const MaterialApp(home: LoginPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Configuración técnica'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '2026');
    await tester.tap(find.text('Validar PIN'));
    await tester.pumpAndSettle();

    expect(find.text('Configuración técnica'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
