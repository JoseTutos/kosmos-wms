import 'package:dio/dio.dart';

/// Excepción estructurada que representa el contrato de error de `/api/v1` o fallos de red.
class ApiException implements Exception {
  const ApiException({
    required this.codigo,
    required this.mensaje,
    this.statusCode,
    this.errores = const {},
    this.datos = const {},
    this.isNetworkError = false,
    this.isTimeout = false,
  });

  final String codigo;
  final String mensaje;
  final int? statusCode;
  final Map<String, List<String>> errores;
  final Map<String, dynamic> datos;
  final bool isNetworkError;
  final bool isTimeout;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isValidation => codigo == 'VALIDACION';
  bool get isPasswordTemporal => codigo == 'PASSWORD_TEMPORAL';

  String? firstFieldError(String field) {
    final list = errores[field];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  /// Construye una `ApiException` a partir de una respuesta HTTP del backend.
  factory ApiException.fromResponse(Response<dynamic> response) {
    final status = response.statusCode;
    final body = response.data;

    if (body is Map<String, dynamic>) {
      final codigo = (body['codigo'] ?? _fallbackCode(status)).toString();
      final mensaje = (body['mensaje'] ?? _fallbackMessage(status)).toString();

      final rawErrores = body['errores'];
      final parsedErrores = <String, List<String>>{};
      if (rawErrores is Map) {
        for (final entry in rawErrores.entries) {
          final key = entry.key.toString();
          final val = entry.value;
          if (val is List) {
            parsedErrores[key] = val.map((e) => e.toString()).toList();
          } else if (val != null) {
            parsedErrores[key] = [val.toString()];
          }
        }
      }

      final rawDatos = body['datos'];
      final parsedDatos = rawDatos is Map
          ? Map<String, dynamic>.from(rawDatos)
          : const <String, dynamic>{};

      if (status == 428) {
        return ApiException(
          codigo: codigo,
          mensaje: 'Error de integración en la solicitud. Intente de nuevo.',
          statusCode: status,
          datos: parsedDatos,
        );
      }

      return ApiException(
        codigo: codigo,
        mensaje: mensaje,
        statusCode: status,
        errores: parsedErrores,
        datos: parsedDatos,
      );
    }

    return ApiException(
      codigo: _fallbackCode(status),
      mensaje: _fallbackMessage(status),
      statusCode: status,
    );
  }

  factory ApiException.fromDio(DioException error, {bool afterRetries = false}) {
    final response = error.response;
    if (response != null) {
      if (afterRetries && (response.statusCode ?? 0) >= 500) {
        return ApiException(
          codigo: 'ERROR_SERVIDOR_REINTENTOS',
          mensaje: 'No se pudo confirmar, revise antes de repetir.',
          statusCode: response.statusCode,
        );
      }
      return ApiException.fromResponse(response);
    }

    final isTimeout = error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout;

    if (afterRetries) {
      return ApiException(
        codigo: isTimeout ? 'TIMEOUT' : 'SIN_RESPUESTA',
        mensaje: 'No se pudo confirmar, revise antes de repetir.',
        isNetworkError: true,
        isTimeout: isTimeout,
      );
    }

    if (isTimeout) {
      return const ApiException(
        codigo: 'TIMEOUT',
        mensaje: 'Tiempo de espera agotado al comunicarse con el servidor.',
        isNetworkError: true,
        isTimeout: true,
      );
    }

    return const ApiException(
      codigo: 'SIN_CONEXION',
      mensaje: 'Sin conexión con el servidor. Verifique la red e intente nuevamente.',
      isNetworkError: true,
    );
  }

  static String _fallbackCode(int? status) {
    return switch (status) {
      401 => 'NO_AUTENTICADO',
      403 => 'SIN_PERMISO',
      404 => 'NO_ENCONTRADO',
      409 => 'IDEMPOTENCIA_EN_PROCESO',
      428 => 'IDEMPOTENCIA_CLAVE_REQUERIDA',
      429 => 'DEMASIADOS_INTENTOS',
      _ when status != null && status >= 500 => 'ERROR_INTERNO',
      _ => 'ERROR_HTTP',
    };
  }

  static String _fallbackMessage(int? status) {
    return switch (status) {
      401 => 'Su sesión no es válida o expiró. Inicie sesión de nuevo.',
      403 => 'Su rol no tiene permiso para esta acción.',
      404 => 'El recurso solicitado no existe.',
      409 => 'La solicitud anterior aún se está procesando.',
      428 => 'Error de integración en la solicitud.',
      429 => 'Demasiadas solicitudes. Espere un momento e intente de nuevo.',
      _ when status != null && status >= 500 =>
        'Error interno del servidor. Intente de nuevo.',
      _ => 'No se pudo completar la solicitud.',
    };
  }

  @override
  String toString() => 'ApiException($codigo, status=$statusCode): $mensaje';
}
