import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/scanner/feedback_service.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../home/services/escaneo_service.dart';
import '../../recepcion/models/recepcion_models.dart';
import '../../recepcion/services/recepcion_service.dart';
import '../models/ubicacion_models.dart';
import '../services/ubicar_service.dart';

class UbicarProvider extends ChangeNotifier {
  UbicarProvider({
    required UbicarServicePort ubicarService,
    required EscaneoServicePort escaneoService,
    required RecepcionServicePort recepcionService,
    required FeedbackPort feedback,
  })  : _ubicarService = ubicarService,
        _escaneoService = escaneoService,
        _recepcionService = recepcionService,
        _feedback = feedback;

  static const _uuid = Uuid();

  final UbicarServicePort _ubicarService;
  final EscaneoServicePort _escaneoService;
  final RecepcionServicePort _recepcionService;
  final FeedbackPort _feedback;

  int _step = 1; // 1: Escanear pallet, 2: Elegir destino, 3: Escanear destino
  PalletModel? _pallet;
  ClienteResumen? _cliente;
  List<DestinoBodega> _destinos = const [];
  DestinoBodega? _selectedBodega;
  String? _selectedUbicacion;
  String _referencia = '';
  bool _loading = false;
  bool _busy = false;
  ResultadoMensaje? _banner;
  UbicacionResultado? _ultimoResultado;

  int get step => _step;
  PalletModel? get pallet => _pallet;
  ClienteResumen? get cliente => _cliente;
  List<DestinoBodega> get destinos => _destinos;
  DestinoBodega? get selectedBodega => _selectedBodega;
  String? get selectedUbicacion => _selectedUbicacion;
  String get referencia => _referencia;
  bool get loading => _loading;
  bool get isBusy => _busy;
  ResultadoMensaje? get banner => _banner;
  UbicacionResultado? get ultimoResultado => _ultimoResultado;

  bool get esTraslado => _pallet?.estaUbicado == true;

  String? get codigoDestinoEsperado {
    final bodega = _selectedBodega;
    if (bodega == null) return null;
    if (bodega.manejaUbicaciones &&
        _selectedUbicacion != null &&
        _selectedUbicacion!.isNotEmpty) {
      return '${bodega.codigo}/$_selectedUbicacion';
    }
    return bodega.codigo;
  }

  void reiniciar() {
    _step = 1;
    _pallet = null;
    _cliente = null;
    _selectedBodega = null;
    _selectedUbicacion = null;
    _referencia = '';
    _banner = null;
    _ultimoResultado = null;
    notifyListeners();
  }

  void clearBanner() {
    _banner = null;
    notifyListeners();
  }

  void volverAPaso1() {
    _step = 1;
    _banner = null;
    notifyListeners();
  }

  void cambiarDestino() {
    _step = 2;
    _banner = null;
    notifyListeners();
  }

  void seleccionarBodega(DestinoBodega? bodega) {
    _selectedBodega = bodega;
    _selectedUbicacion = null;
    notifyListeners();
  }

  void seleccionarUbicacion(String? ubicacion) {
    _selectedUbicacion = ubicacion;
    notifyListeners();
  }

  void setReferencia(String ref) {
    _referencia = ref;
  }

  Future<bool> escanearPallet(String codigo) async {
    if (_busy) return false;
    _busy = true;
    _banner = null;
    _ultimoResultado = null;
    notifyListeners();

    try {
      final scan = await _escaneoService.identificar(codigo);
      if (scan.isBulto) {
        final palletCode = scan.datos['pallet']?.toString();
        await _feedback.playError();
        _banner = ResultadoMensaje.advertencia(
          palletCode != null && palletCode.isNotEmpty
              ? 'El bulto ${scan.codigo} pertenece al pallet $palletCode. Escanee el pallet.'
              : 'El bulto ${scan.codigo} no está en un pallet. Ármelo antes de ubicar.',
          codigo: 'ESCANEE_PALLET',
        );
        return false;
      }

      if (!scan.isPallet) {
        await _feedback.playError();
        _banner = ResultadoMensaje.error(
          'El código ${scan.codigo} corresponde a ${scan.tipo}, no a un pallet (PLT-...).',
          codigo: 'TIPO_INVALIDO',
        );
        return false;
      }

      final pallet = await _recepcionService.verPallet(scan.codigo);
      ClienteResumen? cliente;
      if (pallet.bl != null) {
        try {
          final blResumen = await _recepcionService.obtenerResumen(pallet.bl!.id);
          cliente = blResumen.cliente;
        } catch (_) {
          // Opcional: si falla no bloquea el flujo de ubicación.
        }
      }

      if (pallet.estaAbierto) {
        await _feedback.playError();
        _pallet = pallet;
        _cliente = cliente;
        _banner = ResultadoMensaje.error(
          'El pallet ${pallet.codigo} está ABIERTO. Ciérrelo en Recepción antes de ubicarlo.',
          codigo: 'PALLET_ESTADO_INVALIDO',
        );
        return false;
      }

      if (pallet.estaDespachado) {
        await _feedback.playError();
        _pallet = pallet;
        _cliente = cliente;
        _banner = ResultadoMensaje.error(
          'El pallet ${pallet.codigo} ya fue DESPACHADO.',
          codigo: 'PALLET_ESTADO_INVALIDO',
        );
        return false;
      }

      _pallet = pallet;
      _cliente = cliente;
      await _feedback.playSuccess();
      await cargarDestinos();
      _step = 2;
      return true;
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> cargarDestinos() async {
    _loading = true;
    notifyListeners();
    try {
      _destinos = await _ubicarService.listarDestinos();
      if (_selectedBodega != null) {
        _selectedBodega = _destinos
            .where((d) => d.codigo == _selectedBodega!.codigo)
            .firstOrNull;
      }
    } on ApiException catch (e) {
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  bool confirmarDestinoElegido() {
    final bodega = _selectedBodega;
    if (bodega == null) {
      _banner = ResultadoMensaje.error('Seleccione una bodega de destino.');
      notifyListeners();
      return false;
    }
    if (bodega.manejaUbicaciones &&
        (_selectedUbicacion == null || _selectedUbicacion!.isEmpty)) {
      _banner = ResultadoMensaje.error(
        'La bodega ${bodega.codigo} maneja ubicaciones. Seleccione una ubicación.',
        codigo: 'UBICACION_REQUERIDA',
      );
      notifyListeners();
      return false;
    }
    _banner = null;
    _step = 3;
    notifyListeners();
    return true;
  }

  Future<bool> confirmarEscaneoDestino(
    String escaneo, {
    String? idempotencyKey,
  }) async {
    final pallet = _pallet;
    final bodega = _selectedBodega;
    if (pallet == null || bodega == null || _busy) return false;

    _busy = true;
    _banner = null;
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final res = await _ubicarService.ubicar(
        pallet: pallet.codigo,
        bodega: bodega.codigo,
        ubicacion: bodega.manejaUbicaciones ? _selectedUbicacion : null,
        escaneo: escaneo,
        referencia: _referencia.trim().isEmpty ? null : _referencia.trim(),
        idempotencyKey: key,
      );

      _ultimoResultado = res;
      _pallet = res.pallet;
      await _feedback.playSuccess();

      _banner = res.alertaSobrecupo
          ? ResultadoMensaje.advertencia(
              res.mensaje,
              detalle:
                  'Operación ${res.operacion} confirmada en ${res.bodega.codigo} (${res.bodega.porcentajeOcupacion}% ocupación).',
            )
          : ResultadoMensaje.exito(
              '${res.operacion == 'TRASLADO' ? 'Traslado confirmado' : 'Ubicación confirmada'}: ${res.pallet.codigo} en ${res.bodega.codigo}${res.pallet.ubicacion != null ? '/${res.pallet.ubicacion}' : ''}.',
            );

      return true;
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
