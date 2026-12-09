import '../../../core/models/paginated_response.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/recepcion_models.dart';

abstract class RecepcionServicePort {
  Future<PaginatedResponse<BlResumen>> listarBls({String? query, int page = 1});
  Future<BlRecepcion> obtenerResumen(int blId);
  Future<BlRecepcion> iniciar(int blId, {String? idempotencyKey});
  Future<RegistrarBultosResultado> registrarBultos(
    int blId, {
    required String pesoBrutoKg,
    required List<Map<String, dynamic>> lineas,
    int repetir = 1,
    String? pallet,
    String? idempotencyKey,
  });
  Future<BultoModel> verBulto(String codigo);
  Future<AnularBultoResultado> anularBulto(
    String codigo, {
    String? idempotencyKey,
  });
  Future<BlRecepcion> finalizar(
    int blId, {
    String? observacion,
    String? idempotencyKey,
  });

  Future<CrearPalletResultado> crearPallet(int blId, {String? idempotencyKey});
  Future<PalletModel> verPallet(String codigo);
  Future<PalletModel> agregarBultoAPallet(
    String palletCodigo,
    String bultoCodigo, {
    String? idempotencyKey,
  });
  Future<PalletModel> retirarBultoDePallet(
    String palletCodigo,
    String bultoCodigo, {
    String? idempotencyKey,
  });
  Future<PalletModel> cerrarPallet(
    String palletCodigo, {
    String? idempotencyKey,
  });
  Future<PalletModel> reabrirPallet(
    String palletCodigo, {
    String? idempotencyKey,
  });
  Future<void> eliminarPallet(
    String palletCodigo, {
    String? idempotencyKey,
  });
}

class RecepcionService implements RecepcionServicePort {
  RecepcionService(this._client);

  final ApiClient _client;

  @override
  Future<PaginatedResponse<BlResumen>> listarBls({
    String? query,
    int page = 1,
  }) async {
    final json = await _client.getJson(
      ApiEndpoints.recepciones,
      queryParameters: {
        'page': page,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    return PaginatedResponse.fromJson(json, BlResumen.fromJson);
  }

  @override
  Future<BlRecepcion> obtenerResumen(int blId) async {
    final json = await _client.getJson(ApiEndpoints.recepcion(blId));
    return BlRecepcion.fromJson(json);
  }

  @override
  Future<BlRecepcion> iniciar(int blId, {String? idempotencyKey}) async {
    final json = await _client.postJson(
      ApiEndpoints.iniciarRecepcion(blId),
      idempotencyKey: idempotencyKey,
    );
    return BlRecepcion.fromJson(json);
  }

  @override
  Future<RegistrarBultosResultado> registrarBultos(
    int blId, {
    required String pesoBrutoKg,
    required List<Map<String, dynamic>> lineas,
    int repetir = 1,
    String? pallet,
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.registrarBulto(blId),
      idempotencyKey: idempotencyKey,
      data: {
        'peso_bruto_kg': pesoBrutoKg,
        'lineas': lineas,
        'repetir': repetir,
        if (pallet != null && pallet.trim().isNotEmpty) 'pallet': pallet.trim(),
      },
    );
    return RegistrarBultosResultado.fromJson(json);
  }

  @override
  Future<BultoModel> verBulto(String codigo) async {
    final json = await _client.getJson(ApiEndpoints.bulto(codigo.trim().toUpperCase()));
    return BultoModel.fromJson(json);
  }

  @override
  Future<AnularBultoResultado> anularBulto(
    String codigo, {
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.anularBulto(codigo.trim().toUpperCase()),
      idempotencyKey: idempotencyKey,
    );
    return AnularBultoResultado.fromJson(json);
  }

  @override
  Future<BlRecepcion> finalizar(
    int blId, {
    String? observacion,
    String? idempotencyKey,
  }) async {
    final obs = observacion?.trim();
    final json = await _client.postJson(
      ApiEndpoints.finalizarRecepcion(blId),
      idempotencyKey: idempotencyKey,
      data: {
        if (obs != null && obs.isNotEmpty) 'observacion': obs,
      },
    );
    return BlRecepcion.fromJson(json);
  }

  @override
  Future<CrearPalletResultado> crearPallet(
    int blId, {
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.crearPallet(blId),
      idempotencyKey: idempotencyKey,
    );
    return CrearPalletResultado.fromJson(json);
  }

  @override
  Future<PalletModel> verPallet(String codigo) async {
    final json = await _client.getJson(
      ApiEndpoints.pallet(codigo.trim().toUpperCase()),
    );
    return PalletModel.fromJson(json);
  }

  @override
  Future<PalletModel> agregarBultoAPallet(
    String palletCodigo,
    String bultoCodigo, {
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.palletBultos(palletCodigo.trim().toUpperCase()),
      idempotencyKey: idempotencyKey,
      data: {'bulto': bultoCodigo.trim().toUpperCase()},
    );
    return PalletModel.fromJson(json);
  }

  @override
  Future<PalletModel> retirarBultoDePallet(
    String palletCodigo,
    String bultoCodigo, {
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.palletRetirar(palletCodigo.trim().toUpperCase()),
      idempotencyKey: idempotencyKey,
      data: {'bulto': bultoCodigo.trim().toUpperCase()},
    );
    return PalletModel.fromJson(json);
  }

  @override
  Future<PalletModel> cerrarPallet(
    String palletCodigo, {
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.palletCerrar(palletCodigo.trim().toUpperCase()),
      idempotencyKey: idempotencyKey,
    );
    return PalletModel.fromJson(json);
  }

  @override
  Future<PalletModel> reabrirPallet(
    String palletCodigo, {
    String? idempotencyKey,
  }) async {
    final json = await _client.postJson(
      ApiEndpoints.palletReabrir(palletCodigo.trim().toUpperCase()),
      idempotencyKey: idempotencyKey,
    );
    return PalletModel.fromJson(json);
  }

  @override
  Future<void> eliminarPallet(
    String palletCodigo, {
    String? idempotencyKey,
  }) async {
    await _client.delete(
      ApiEndpoints.pallet(palletCodigo.trim().toUpperCase()),
      idempotencyKey: idempotencyKey,
    );
  }
}
