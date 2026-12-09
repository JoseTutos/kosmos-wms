import '../../../core/models/escaneo_resultado.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

abstract class EscaneoServicePort {
  Future<EscaneoResultado> identificar(String codigo);
}

class EscaneoService implements EscaneoServicePort {
  EscaneoService(this._client);

  final ApiClient _client;

  @override
  Future<EscaneoResultado> identificar(String codigo) async {
    final json = await _client.getJson(ApiEndpoints.escaneo(codigo));
    return EscaneoResultado.fromJson(json);
  }
}
