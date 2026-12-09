import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../core/scanner/feedback_service.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../models/aforo_models.dart';
import '../services/aforo_service.dart';

class SerializarOutcome {
  const SerializarOutcome({
    required this.resultado,
    required this.printResult,
  });

  final GenerarSerialesResultado resultado;
  final PrintResult printResult;
}

class AforoProvider extends ChangeNotifier {
  AforoProvider({
    required AforoServicePort service,
    required ZplPrinterPort printer,
    required FeedbackPort feedback,
  })  : _service = service,
        _printer = printer,
        _feedback = feedback;

  static const _uuid = Uuid();

  final AforoServicePort _service;
  final ZplPrinterPort _printer;
  final FeedbackPort _feedback;

  List<AforoModel> _aforos = const [];
  bool _loadingList = false;
  bool _loadingMore = false;
  int _currentPage = 1;
  bool _hasMore = false;
  String? _listError;

  AforoModel? _aforo;
  int? _selectedDetalleId;
  String? _bultoFilter;
  bool _loadingDetalle = false;
  bool _busy = false;
  ResultadoMensaje? _banner;
  Map<String, List<String>> _fieldErrors = const {};

  List<AforoModel> get aforos => _aforos;
  bool get loadingList => _loadingList;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get listError => _listError;

  AforoModel? get aforo => _aforo;
  int? get selectedDetalleId => _selectedDetalleId;
  String? get bultoFilter => _bultoFilter;
  bool get loadingDetalle => _loadingDetalle;
  bool get isBusy => _busy;
  ResultadoMensaje? get banner => _banner;
  Map<String, List<String>> get fieldErrors => _fieldErrors;

  AforoDetalleModel? get selectedDetalle {
    final current = _aforo;
    if (current == null || current.detalles.isEmpty) return null;
    if (_selectedDetalleId != null) {
      final found = current.detalles
          .where((d) => d.id == _selectedDetalleId)
          .firstOrNull;
      if (found != null) return found;
    }
    return current.detalles.first;
  }

  List<AforoDetalleModel> get filteredDetalles {
    final current = _aforo;
    if (current == null) return const [];
    final filter = _bultoFilter?.trim().toUpperCase();
    if (filter == null || filter.isEmpty) return current.detalles;
    return current.detalles
        .where((d) => d.bulto.toUpperCase() == filter)
        .toList();
  }

  void clearBanner() {
    _banner = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  void selectDetalle(int detalleId) {
    _selectedDetalleId = detalleId;
    _banner = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  void clearBultoFilter() {
    _bultoFilter = null;
    notifyListeners();
  }

  Future<void> cargarAforos() async {
    _loadingList = true;
    _listError = null;
    notifyListeners();

    try {
      final res = await _service.listarAforos(page: 1);
      _aforos = res.items.where((a) => a.estaEnProceso).toList();
      _currentPage = res.currentPage;
      _hasMore = res.hasMore;
    } on ApiException catch (e) {
      _listError = e.mensaje;
    } finally {
      _loadingList = false;
      notifyListeners();
    }
  }

  Future<void> cargarMasAforos() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    notifyListeners();

    try {
      final res = await _service.listarAforos(page: _currentPage + 1);
      _aforos = [
        ..._aforos,
        ...res.items.where((a) => a.estaEnProceso),
      ];
      _currentPage = res.currentPage;
      _hasMore = res.hasMore;
    } on ApiException catch (e) {
      _listError = e.mensaje;
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> cargarAforo(int aforoId, {bool resetSelection = false}) async {
    _loadingDetalle = true;
    if (resetSelection) {
      _selectedDetalleId = null;
      _bultoFilter = null;
      _banner = null;
      _fieldErrors = const {};
    }
    notifyListeners();

    try {
      final loaded = await _service.obtenerAforo(aforoId);
      _aforo = loaded;
      if (loaded.detalles.isNotEmpty) {
        final stillExists = _selectedDetalleId != null &&
            loaded.detalles.any((d) => d.id == _selectedDetalleId);
        if (!stillExists) {
          _selectedDetalleId = loaded.detalles.first.id;
        }
      }
    } on ApiException catch (e) {
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
    } finally {
      _loadingDetalle = false;
      notifyListeners();
    }
  }

  /// Ubica líneas de un bulto escaneado (`BUL-...`), sin confundir el código del bulto con `detalle_id`.
  Future<void> filtrarPorBultoEscaneado(String codigoBulto) async {
    final current = _aforo;
    if (current == null) return;
    final upper = codigoBulto.trim().toUpperCase();
    final matches =
        current.detalles.where((d) => d.bulto.toUpperCase() == upper).toList();

    if (matches.isEmpty) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(
        'El bulto $upper no pertenece a este aforo.',
        codigo: 'BULTO_NO_EN_AFORO',
      );
      notifyListeners();
      return;
    }

    await _feedback.playSuccess();
    _bultoFilter = upper;
    _selectedDetalleId = matches.first.id;
    _banner = matches.length > 1
        ? ResultadoMensaje.info(
            'El bulto $upper contiene ${matches.length} productos. Seleccione la línea correspondiente antes de contar.',
          )
        : ResultadoMensaje.exito('Bulto $upper seleccionado.');
    notifyListeners();
  }

  Future<bool> registrarConteo({
    required int aforoId,
    required int detalleId,
    required String cantidad,
    String? idempotencyKey,
  }) async {
    if (_busy) return false;
    _busy = true;
    _banner = null;
    _fieldErrors = const {};
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final res = await _service.registrarConteo(
        aforoId,
        detalleId: detalleId,
        cantidad: cantidad,
        idempotencyKey: key,
      );

      final current = _aforo;
      if (current != null) {
        final nextDetalles = current.detalles
            .map((d) => d.id == res.detalle.id ? res.detalle : d)
            .toList();
        _aforo = current.copyWith(
          lineasTotal: res.lineasTotal,
          lineasContadas: res.lineasContadas,
          detalles: nextDetalles,
        );
      }

      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito(
        'Conteo guardado para ${res.detalle.sku} (${res.detalle.bulto}).',
        detalle: res.detalle.serializable && res.detalle.seriales == 0
            ? 'Si esta línea requiere seriales, genere o regenere las etiquetas seriales.'
            : null,
      );
      return true;
    } on ApiException catch (e) {
      await _feedback.playError();
      _fieldErrors = e.errores;
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<SerializarOutcome?> generarSeriales({
    required int aforoId,
    required int detalleId,
    String? idempotencyKey,
  }) async {
    if (_busy) return null;
    _busy = true;
    _banner = null;
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final res = await _service.generarSeriales(
        aforoId,
        detalleId: detalleId,
        idempotencyKey: key,
      );

      final current = _aforo;
      if (current != null) {
        final nextDetalles = current.detalles
            .map((d) =>
                d.id == res.detalleId ? d.copyWith(seriales: res.total) : d)
            .toList();
        _aforo = current.copyWith(detalles: nextDetalles);
      }

      await _feedback.playSuccess();
      final etiquetas = res.seriales.map((s) => s.toEtiqueta()).toList();
      final printResult = await _printer.printLabels(etiquetas);

      _banner = printResult.success
          ? ResultadoMensaje.exito(
              '${res.total} seriales generados e impresos para ${res.sku}.',
            )
          : ResultadoMensaje.advertencia(
              '${res.total} seriales generados en el servidor, pero falló la impresora.',
              detalle: printResult.message,
            );

      return SerializarOutcome(resultado: res, printResult: printResult);
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
