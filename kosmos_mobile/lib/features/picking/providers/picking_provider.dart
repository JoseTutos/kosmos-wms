import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/scanner/feedback_service.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../models/picking_models.dart';
import '../services/picking_service.dart';

class PickingProvider extends ChangeNotifier {
  PickingProvider({
    required PickingServicePort service,
    required FeedbackPort feedback,
  })  : _service = service,
        _feedback = feedback;

  static const _uuid = Uuid();

  final PickingServicePort _service;
  final FeedbackPort _feedback;

  List<OrdenSalida> _ordenes = const [];
  bool _loadingList = false;
  bool _loadingMore = false;
  int _currentPage = 1;
  bool _hasMore = false;
  String? _listError;

  OrdenSalida? _orden;
  bool _loadingOrden = false;
  bool _busy = false;
  ResultadoMensaje? _banner;
  List<String> _palletMixtoBultos = const [];
  List<OrdenLinea> _lineasSeleccion = const [];
  final List<HistorialEscaneoItem> _historialEscaneos = [];

  Uint8List? _notaPdfBytes;
  bool _loadingNota = false;
  String? _notaError;

  List<OrdenSalida> get ordenes => _ordenes;
  List<OrdenSalida> get ordenesEnPicking =>
      _ordenes.where((o) => o.estaEnPicking).toList();
  List<OrdenSalida> get ordenesPendientes =>
      _ordenes.where((o) => o.estaPendiente).toList();

  bool get loadingList => _loadingList;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get listError => _listError;

  OrdenSalida? get orden => _orden;
  bool get loadingOrden => _loadingOrden;
  bool get isBusy => _busy;
  ResultadoMensaje? get banner => _banner;
  List<String> get palletMixtoBultos => _palletMixtoBultos;
  List<OrdenLinea> get lineasSeleccion => _lineasSeleccion;
  List<HistorialEscaneoItem> get historialEscaneos =>
      List.unmodifiable(_historialEscaneos);

  Uint8List? get notaPdfBytes => _notaPdfBytes;
  bool get loadingNota => _loadingNota;
  String? get notaError => _notaError;

  void clearBanner() {
    _banner = null;
    _palletMixtoBultos = const [];
    notifyListeners();
  }

  void clearSeleccion() {
    _lineasSeleccion = const [];
    notifyListeners();
  }

  Future<void> cargarOrdenes() async {
    _loadingList = true;
    _listError = null;
    notifyListeners();

    try {
      final res = await _service.listarOrdenes(page: 1);
      _ordenes = res.items;
      _currentPage = res.currentPage;
      _hasMore = res.hasMore;
    } on ApiException catch (e) {
      _listError = e.mensaje;
    } finally {
      _loadingList = false;
      notifyListeners();
    }
  }

  Future<void> cargarMasOrdenes() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    notifyListeners();

    try {
      final res = await _service.listarOrdenes(page: _currentPage + 1);
      _ordenes = [..._ordenes, ...res.items];
      _currentPage = res.currentPage;
      _hasMore = res.hasMore;
    } on ApiException catch (e) {
      _listError = e.mensaje;
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> cargarOrden(int ordenId, {bool resetHistorial = false}) async {
    _loadingOrden = true;
    if (resetHistorial) {
      _historialEscaneos.clear();
      _palletMixtoBultos = const [];
      _lineasSeleccion = const [];
      _banner = null;
      _notaPdfBytes = null;
      _notaError = null;
    }
    notifyListeners();

    try {
      _orden = await _service.obtenerOrden(ordenId);
    } on ApiException catch (e) {
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
    } finally {
      _loadingOrden = false;
      notifyListeners();
    }
  }

  Future<bool> tomarOrden(int ordenId) async {
    if (_busy) return false;
    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      final loaded = await _service.tomarOrden(ordenId, idempotencyKey: key);
      _orden = loaded;
      _ordenes = _ordenes.map((o) => o.id == loaded.id ? loaded : o).toList();
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito(
        'Orden ${loaded.consecutivo} tomada para picking.',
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

  Future<EscaneoPickingResultado?> escanearCodigo(
    int ordenId,
    String codigo, {
    String? idempotencyKey,
  }) async {
    if (_busy) return null;
    final clean = codigo.trim().toUpperCase();
    if (clean.isEmpty) return null;

    _busy = true;
    _banner = null;
    _palletMixtoBultos = const [];
    _lineasSeleccion = const [];
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final res = await _service.escanear(ordenId, clean, idempotencyKey: key);
      _aplicarLineasActualizadas(res.lineas, res.avance);
      await _feedback.playSuccess();

      _historialEscaneos.insert(
        0,
        HistorialEscaneoItem(
          codigo: res.codigo,
          mensaje: res.mensaje,
          esExito: true,
          hora: DateTime.now(),
        ),
      );
      if (_historialEscaneos.length > 25) {
        _historialEscaneos.removeLast();
      }

      if (res.esSeleccionar) {
        _lineasSeleccion = res.lineas;
        _banner = ResultadoMensaje.info(res.mensaje);
      } else {
        _banner = ResultadoMensaje.exito(res.mensaje);
      }
      return res;
    } on ApiException catch (e) {
      await _feedback.playError();
      if (e.codigo == 'PALLET_MIXTO' && e.datos['bultos'] is List) {
        _palletMixtoBultos =
            (e.datos['bultos'] as List).map((x) => x.toString()).toList();
      }
      _historialEscaneos.insert(
        0,
        HistorialEscaneoItem(
          codigo: clean,
          mensaje: e.mensaje,
          esExito: false,
          hora: DateTime.now(),
          codigoTecnico: e.codigo,
        ),
      );
      if (_historialEscaneos.length > 25) {
        _historialEscaneos.removeLast();
      }
      _banner = ResultadoMensaje.error(
        e.mensaje,
        codigo: e.codigo,
        detalle: _palletMixtoBultos.isNotEmpty
            ? 'Bultos en este pallet: ${_palletMixtoBultos.join(', ')}'
            : null,
      );
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> confirmarCantidadParcial({
    required int ordenId,
    required int detalleId,
    required String cantidad,
    String? idempotencyKey,
  }) async {
    if (_busy) return false;
    _busy = true;
    _banner = null;
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final res = await _service.confirmarCantidad(
        ordenId,
        detalleId: detalleId,
        cantidad: cantidad,
        idempotencyKey: key,
      );
      _aplicarLineasActualizadas([res.linea], res.avance);
      _lineasSeleccion = _lineasSeleccion
          .map((l) => l.id == res.linea.id ? res.linea : l)
          .toList();

      await _feedback.playSuccess();
      _banner = res.linea.corta
          ? ResultadoMensaje.advertencia(
              'Línea ${res.linea.sku} confirmada corta (${res.linea.confirmada} de ${res.linea.solicitada} ${res.linea.unidad}).',
              detalle:
                  'Recuerde que una línea corta requiere cierre parcial autorizado por el Supervisor en la web.',
            )
          : ResultadoMensaje.exito(
              'Cantidad confirmada para ${res.linea.sku} (${res.linea.bulto}).',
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

  Future<OrdenSalida?> finalizarDespacho(
    int ordenId, {
    String? idempotencyKey,
  }) async {
    if (_busy) return null;
    _busy = true;
    _banner = null;
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final despachada =
          await _service.finalizar(ordenId, idempotencyKey: key);
      _orden = despachada;
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito(
        'Orden ${despachada.consecutivo} despachada correctamente.',
      );
      return despachada;
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> cargarNotaPdf(int ordenId) async {
    _loadingNota = true;
    _notaError = null;
    _notaPdfBytes = null;
    notifyListeners();

    try {
      _notaPdfBytes = await _service.descargarNotaPdf(ordenId);
    } on ApiException catch (e) {
      _notaError = e.mensaje;
    } catch (e) {
      _notaError = 'No se pudo descargar la Nota de Entrega: $e';
    } finally {
      _loadingNota = false;
      notifyListeners();
    }
  }

  void _aplicarLineasActualizadas(
    List<OrdenLinea> actualizadas,
    OrdenAvance nuevoAvance,
  ) {
    final current = _orden;
    if (current == null) return;
    final byId = {for (final l in actualizadas) l.id: l};
    final nextBls = current.bls?.map((tarjeta) {
      final nextLineas =
          tarjeta.lineas.map((l) => byId[l.id] ?? l).toList();
      return tarjeta.copyWith(lineas: nextLineas);
    }).toList();

    _orden = current.copyWith(avance: nuevoAvance, bls: nextBls);
  }
}
