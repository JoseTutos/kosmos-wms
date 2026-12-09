import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/ubicacion_models.dart';

abstract class UbicarServicePort {
  Future<List<DestinoBodega>> listarDestinos();
  Future<UbicacionResultado> ubicar({
    required String pallet,
    required String bodega,
    String? ubicacion,
    required String escaneo,
    String? referencia,
    String? idempotencyKey,
  });
}

class UbicarService implements UbicarServicePort {
  UbicarService(this._client);

  final ApiClient _client;

  @override
  Future<List<DestinoBodega>> listarDestinos() async {
    final json = await _client.getJson(ApiEndpoints.almacenamientoDestinos);
    final raw = (json['data'] as List?) ?? const [];
    return raw
        .whereType<Map>()
        .map((e) => DestinoBodega.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<UbicacionResultado> ubicar({
    required String pallet,
    required String bodega,
    String? ubicacion,
    required String escaneo,
    String? referencia,
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.ubicar,
      idempotencyKey: idempotencyKey,
      data: {
        'pallet': pallet.trim().toUpperCase(),
        'bodega': bodega.trim(),
        if (ubicacion != null && ubicacion.trim().isNotEmpty)
          'ubicacion': ubicacion.trim(),
        'escaneo': escaneo.trim(),
        if (referencia != null && referencia.trim().isNotEmpty)
          'referencia': referencia.trim(),
      },
    );
    return UbicacionResultado.fromJson(json);
  }
}
