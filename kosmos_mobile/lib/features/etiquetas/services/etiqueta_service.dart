import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/printing/etiqueta_model.dart';
import '../models/motivo_reimpresion.dart';

abstract class EtiquetaServicePort {
  Future<EtiquetaZpl> reimprimir({
    required String tipo,
    required String codigo,
    MotivoReimpresion? motivo,
    String? detalle,
    String? idempotencyKey,
  });
}

class EtiquetaService implements EtiquetaServicePort {
  EtiquetaService(this._client);

  final ApiClient _client;

  @override
  Future<EtiquetaZpl> reimprimir({
    required String tipo,
    required String codigo,
    MotivoReimpresion? motivo,
    String? detalle,
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.reimprimirEtiqueta,
      idempotencyKey: idempotencyKey,
      data: {
        'tipo': tipo,
        'codigo': codigo.trim().toUpperCase(),
        if (motivo != null) 'motivo': motivo.apiValue,
        if (motivo == MotivoReimpresion.otro &&
            detalle != null &&
            detalle.trim().isNotEmpty)
          'detalle': detalle.trim(),
      },
    );
    return EtiquetaZpl.fromJson(json);
  }
}
