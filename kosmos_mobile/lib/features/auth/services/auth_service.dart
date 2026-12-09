import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/usuario.dart';

class LoginResultado {
  const LoginResultado({
    required this.token,
    required this.tipo,
    required this.usuario,
    this.expiraEn,
  });

  final String token;
  final String tipo;
  final Usuario usuario;
  final String? expiraEn;

  factory LoginResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return LoginResultado(
      token: (data['token'] ?? '').toString(),
      tipo: (data['tipo'] ?? 'Bearer').toString(),
      expiraEn: data['expira_en']?.toString(),
      usuario: Usuario.fromJson(
        Map<String, dynamic>.from(data['usuario'] as Map),
      ),
    );
  }
}

abstract class AuthServicePort {
  Future<LoginResultado> login({
    required String email,
    required String password,
    required String dispositivo,
  });

  Future<Usuario> me();

  Future<Usuario> cambiarPassword({
    required String passwordActual,
    required String password,
    required String passwordConfirmation,
    String? idempotencyKey,
  });

  Future<void> logout();
}

class AuthService implements AuthServicePort {
  AuthService(this._client);

  final ApiClient _client;

  @override
  Future<LoginResultado> login({
    required String email,
    required String password,
    required String dispositivo,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.login,
      skipAuth: true,
      data: {
        'email': email.trim(),
        'password': password,
        'dispositivo': dispositivo.trim(),
      },
    );
    return LoginResultado.fromJson(json);
  }

  @override
  Future<Usuario> me() async {
    final json = await _client.getJson(ApiEndpoints.me);
    return Usuario.fromJson(json);
  }

  @override
  Future<Usuario> cambiarPassword({
    required String passwordActual,
    required String password,
    required String passwordConfirmation,
    String? idempotencyKey,
  }) async {
    final json = await _client.putJson(
      ApiEndpoints.password,
      idempotencyKey: idempotencyKey,
      data: {
        'password_actual': passwordActual,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
    return Usuario.fromJson(json);
  }

  @override
  Future<void> logout() async {
    await _client.postJson(ApiEndpoints.logout);
  }
}
