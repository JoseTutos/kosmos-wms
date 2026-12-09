import '../../../core/models/paginated_response.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/aforo_models.dart';

abstract class AforoServicePort {
  Future<PaginatedResponse<AforoModel>> listarAforos({int page = 1});
  Future<AforoModel> obtenerAforo(int id);
  Future<ConteoResultado> registrarConteo(
    int aforoId, {
    required int detalleId,
    required String cantidad,
    String? idempotencyKey,
  });
  Future<GenerarSerialesResultado> generarSeriales(
    int aforoId, {
    required int detalleId,
    String? idempotencyKey,
  });
}

class AforoService implements AforoServicePort {
  AforoService(this._client);

  final ApiClient _client;

  @override
  Future<PaginatedResponse<AforoModel>> listarAforos({int page = 1}) async {
    final json = await _client.getJson(
      ApiEndpoints.aforos,
      queryParameters: {'page': page},
    );
    return PaginatedResponse.fromJson(json, AforoModel.fromJson);
  }

  @override
  Future<AforoModel> obtenerAforo(int id) async {
    final json = await _client.getJson(ApiEndpoints.aforo(id));
    return AforoModel.fromJson(json);
  }

  @override
  Future<ConteoResultado> registrarConteo(
    int aforoId, {
    required int detalleId,
    required String cantidad,
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.aforoConteos(aforoId),
      idempotencyKey: idempotencyKey,
      data: {
        'detalle_id': detalleId,
        'cantidad': cantidad,
      },
    );
    return ConteoResultado.fromJson(json);
  }

  @override
  Future<GenerarSerialesResultado> generarSeriales(
    int aforoId, {
    required int detalleId,
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.aforoSeriales(aforoId),
      idempotencyKey: idempotencyKey,
      data: {'detalle_id': detalleId},
    );
    return GenerarSerialesResultado.fromJson(json);
  }
}
