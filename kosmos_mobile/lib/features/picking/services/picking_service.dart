import 'dart:typed_data';

import '../../../core/models/paginated_response.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/picking_models.dart';

abstract class PickingServicePort {
  Future<PaginatedResponse<OrdenSalida>> listarOrdenes({int page = 1});
  Future<OrdenSalida> obtenerOrden(int ordenId);
  Future<OrdenSalida> tomarOrden(int ordenId, {String? idempotencyKey});
  Future<EscaneoPickingResultado> escanear(
    int ordenId,
    String codigo, {
    String? idempotencyKey,
  });
  Future<ConfirmarPickingResultado> confirmarCantidad(
    int ordenId, {
    required int detalleId,
    required String cantidad,
    String? idempotencyKey,
  });
  Future<OrdenSalida> finalizar(int ordenId, {String? idempotencyKey});
  Future<Uint8List> descargarNotaPdf(int ordenId);
}

class PickingService implements PickingServicePort {
  PickingService(this._client);

  final ApiClient _client;

  @override
  Future<PaginatedResponse<OrdenSalida>> listarOrdenes({int page = 1}) async {
    final json = await _client.getJson(
      ApiEndpoints.picking,
      queryParameters: {'page': page},
    );
    return PaginatedResponse.fromJson(json, OrdenSalida.fromJson);
  }

  @override
  Future<OrdenSalida> obtenerOrden(int ordenId) async {
    final json = await _client.getJson(ApiEndpoints.pickingOrden(ordenId));
    return OrdenSalida.fromJson(json);
  }

  @override
  Future<OrdenSalida> tomarOrden(int ordenId, {String? idempotencyKey}) async {
    final json = await _client.postJson(
      ApiEndpoints.pickingTomar(ordenId),
      idempotencyKey: idempotencyKey,
    );
    return OrdenSalida.fromJson(json);
  }

  @override
  Future<EscaneoPickingResultado> escanear(
    int ordenId,
    String codigo, {
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.pickingEscanear(ordenId),
      idempotencyKey: idempotencyKey,
      data: {'codigo': codigo.trim().toUpperCase()},
    );
    return EscaneoPickingResultado.fromJson(json);
  }

  @override
  Future<ConfirmarPickingResultado> confirmarCantidad(
    int ordenId, {
    required int detalleId,
    required String cantidad,
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.pickingConfirmar(ordenId),
      idempotencyKey: idempotencyKey,
      data: {
        'detalle_id': detalleId,
        'cantidad': cantidad,
      },
    );
    return ConfirmarPickingResultado.fromJson(json);
  }

  @override
  Future<OrdenSalida> finalizar(int ordenId, {String? idempotencyKey}) async {
    final json = await _client.postJson(
      ApiEndpoints.pickingFinalizar(ordenId),
      idempotencyKey: idempotencyKey,
    );
    return OrdenSalida.fromJson(json);
  }

  @override
  Future<Uint8List> descargarNotaPdf(int ordenId) async {
    final bytes = await _client.getBytes(ApiEndpoints.pickingNota(ordenId));
    return Uint8List.fromList(bytes);
  }
}
