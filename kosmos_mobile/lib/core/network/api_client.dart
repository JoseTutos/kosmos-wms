import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../config/config_service.dart';
import '../errors/api_exception.dart';
import '../security/secure_storage_service.dart';
import 'connectivity_service.dart';

/// Cliente HTTP único (Dio) para `/api/v1`:
/// - Keep-alive activo, connectTimeout 10 s, receiveTimeout 15 s.
/// - Bearer token de Laravel Sanctum desde almacenamiento seguro.
/// - `Idempotency-Key` UUID v4 por acción con reintento seguro (409 y 5xx/red hasta 3 intentos).
/// - Soporte estricto de CA pública personalizada sin deshabilitar validación TLS.
class ApiClient {
  ApiClient({
    required ConfigService configService,
    required SecureStoragePort secureStorage,
    required ConnectivityService connectivityService,
    VoidCallback? onUnauthorized,
    VoidCallback? onPasswordTemporal,
    void Function(String mensaje)? onForbidden,
    Dio? dio,
  })  : _configService = configService,
        _secureStorage = secureStorage,
        _connectivityService = connectivityService,
        _onUnauthorized = onUnauthorized,
        _onPasswordTemporal = onPasswordTemporal,
        _onForbidden = onForbidden {
    _dio = dio ??
        Dio(
          BaseOptions(
            baseUrl: _configService.config.apiBaseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 10),
            persistentConnection: true,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Connection': 'keep-alive',
            },
          ),
        );

    _configureTlsAdapter();
    _attachInterceptors();
    _configService.addListener(_onConfigChanged);
  }

  static const _uuid = Uuid();

  final ConfigService _configService;
  final SecureStoragePort _secureStorage;
  final ConnectivityService _connectivityService;
  VoidCallback? _onUnauthorized;
  VoidCallback? _onPasswordTemporal;
  void Function(String mensaje)? _onForbidden;

  late final Dio _dio;
  Dio get dio => _dio;

  void setAuthCallbacks({
    VoidCallback? onUnauthorized,
    VoidCallback? onPasswordTemporal,
    void Function(String mensaje)? onForbidden,
  }) {
    _onUnauthorized = onUnauthorized;
    _onPasswordTemporal = onPasswordTemporal;
    _onForbidden = onForbidden;
  }

  void _onConfigChanged() {
    _dio.options.baseUrl = _configService.config.apiBaseUrl;
    _configureTlsAdapter();
  }

  void _configureTlsAdapter() {
    if (kIsWeb) return;
    final adapter = _dio.httpClientAdapter;
    if (adapter is IOHttpClientAdapter) {
      final pem = _configService.config.caCertificatePem;
      adapter.createHttpClient = () {
        SecurityContext? context;
        if (pem != null && pem.trim().isNotEmpty) {
          context = SecurityContext(withTrustedRoots: true);
          try {
            context.setTrustedCertificatesBytes(utf8.encode(pem));
          } catch (_) {
            // Si el PEM configurado fuera inválido, se conserva el contexto estándar sin relajar TLS.
            context = SecurityContext(withTrustedRoots: true);
          }
        }
        final client = HttpClient(context: context);
        client.idleTimeout = const Duration(seconds: 30);
        client.connectionTimeout = const Duration(seconds: 10);
        // Nunca se deshabilita badCertificateCallback.
        return client;
      };
    }
  }

  void _attachInterceptors() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['skipAuth'] != true) {
            final token = await _secureStorage.readToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }

          final method = options.method.toUpperCase();
          final isAuthSkip = options.path.endsWith('/auth/login') ||
              options.path.endsWith('/auth/logout');
          final needsIdempotency =
              !isAuthSkip && (method == 'POST' || method == 'PUT' || method == 'PATCH' || method == 'DELETE');

          if (needsIdempotency) {
            final existingKey = options.extra['idempotencyKey'] as String?;
            final key = (existingKey != null && existingKey.isNotEmpty)
                ? existingKey
                : _uuid.v4();
            options.extra['idempotencyKey'] = key;
            options.headers['Idempotency-Key'] = key;
          }

          handler.next(options);
        },
        onResponse: (response, handler) {
          _connectivityService.reportServerReachable(true);
          handler.next(response);
        },
        onError: (error, handler) async {
          final response = error.response;
          if (response == null) {
            _connectivityService.reportServerReachable(
              false,
              error: 'Sin respuesta del servidor',
            );
          } else {
            _connectivityService.reportServerReachable(true);
          }

          // Reintentos automáticos seguros con exactamente la MISMA Idempotency-Key.
          if (_shouldRetry(error)) {
            final attempt = (error.requestOptions.extra['retryAttempt'] as int?) ?? 0;
            if (attempt < 2) {
              final nextAttempt = attempt + 1;
              error.requestOptions.extra['retryAttempt'] = nextAttempt;

              final is409 = response?.statusCode == 409;
              final delay = is409
                  ? const Duration(seconds: 2)
                  : Duration(milliseconds: 600 * nextAttempt);
              await Future<void>.delayed(delay);

              try {
                final retryResponse = await _dio.fetch<dynamic>(error.requestOptions);
                handler.resolve(retryResponse);
                return;
              } on DioException catch (retryError) {
                if ((retryError.requestOptions.extra['retryAttempt'] as int?) == 2 &&
                    _isServerOrNetworkFailure(retryError)) {
                  retryError.requestOptions.extra['exhaustedRetries'] = true;
                }
                error = retryError;
              }
            } else if (_isServerOrNetworkFailure(error)) {
              error.requestOptions.extra['exhaustedRetries'] = true;
            }
          }

          final status = error.response?.statusCode;
          if (status == 401 && error.requestOptions.extra['skipAuth'] != true) {
            _onUnauthorized?.call();
          } else if (status == 403) {
            final apiErr = ApiException.fromResponse(error.response!);
            if (apiErr.isPasswordTemporal) {
              _onPasswordTemporal?.call();
            } else {
              _onForbidden?.call(apiErr.mensaje);
            }
          }

          handler.next(error);
        },
      ),
    );
  }

  bool _shouldRetry(DioException error) {
    final opts = error.requestOptions;
    if (opts.extra['skipRetry'] == true) return false;

    final method = opts.method.toUpperCase();
    final hasIdempotencyKey = opts.headers.containsKey('Idempotency-Key') ||
        (opts.extra['idempotencyKey'] as String?)?.isNotEmpty == true;

    final status = error.response?.statusCode;
    if (status == 409) {
      final data = error.response?.data;
      final codigo = data is Map ? data['codigo']?.toString() : null;
      return codigo == 'IDEMPOTENCIA_EN_PROCESO' && hasIdempotencyKey;
    }

    if (method == 'GET') {
      return _isServerOrNetworkFailure(error);
    }

    return hasIdempotencyKey && _isServerOrNetworkFailure(error);
  }

  bool _isServerOrNetworkFailure(DioException error) {
    final status = error.response?.statusCode;
    if (status == null) return true;
    return status >= 500;
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final res = await _dio.get<dynamic>(path, queryParameters: queryParameters);
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<int>> getBytes(String path) async {
    try {
      final res = await _dio.get<List<int>>(
        path,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {'Accept': 'application/pdf, */*'},
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      return res.data ?? const <int>[];
    } on DioException catch (e) {
      if (e.response?.data is List<int>) {
        // Intenta decodificar JSON de error si Laravel devolvió 422/403 como bytes.
        try {
          final text = utf8.decode(e.response!.data as List<int>);
          final decoded = jsonDecode(text);
          if (decoded is Map<String, dynamic>) {
            e.response!.data = decoded;
          }
        } catch (_) {}
      }
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? data,
    String? idempotencyKey,
    bool skipAuth = false,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        path,
        data: data ?? const <String, dynamic>{},
        options: Options(
          extra: {
            if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
            if (skipAuth) 'skipAuth': true,
          },
        ),
      );
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Map<String, dynamic>? data,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _dio.put<dynamic>(
        path,
        data: data ?? const <String, dynamic>{},
        options: Options(
          extra: {
            if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
          },
        ),
      );
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> delete(
    String path, {
    String? idempotencyKey,
  }) async {
    try {
      await _dio.delete<dynamic>(
        path,
        options: Options(
          extra: {
            if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
          },
        ),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  ApiException _mapError(DioException e) {
    final exhausted = e.requestOptions.extra['exhaustedRetries'] == true;
    return ApiException.fromDio(e, afterRetries: exhausted);
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const <String, dynamic>{};
  }

  void dispose() {
    _configService.removeListener(_onConfigChanged);
  }
}
