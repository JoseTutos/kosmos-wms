import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/printing/etiqueta_model.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../core/scanner/feedback_service.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../models/recepcion_models.dart';
import '../services/recepcion_service.dart';

class BultoRegistroOutcome {
  const BultoRegistroOutcome({
    required this.resultado,
    required this.printResult,
  });

  final RegistrarBultosResultado resultado;
  final PrintResult printResult;
}

class RecepcionProvider extends ChangeNotifier {
  RecepcionProvider({
    required RecepcionServicePort service,
    required ZplPrinterPort printer,
    required FeedbackPort feedback,
  })  : _service = service,
        _printer = printer,
        _feedback = feedback;

  static const _uuid = Uuid();

  final RecepcionServicePort _service;
  final ZplPrinterPort _printer;
  final FeedbackPort _feedback;

  // Listado de BLs
  List<BlResumen> _bls = const [];
  bool _loadingList = false;
  bool _loadingMore = false;
  int _currentPage = 1;
  bool _hasMore = false;
  String _searchQuery = '';
  String? _listError;

  // Recepción activa
  BlRecepcion? _recepcion;
  bool _loadingDetalle = false;
  bool _busy = false;
  ResultadoMensaje? _banner;
  Map<String, List<String>> _fieldErrors = const {};
  final List<BultoModel> _bultosEnSesion = [];
  List<String> _bultosSinPalletDetectados = const [];

  List<BlResumen> get bls => _bls;
  bool get loadingList => _loadingList;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String get searchQuery => _searchQuery;
  String? get listError => _listError;

  BlRecepcion? get recepcion => _recepcion;
  bool get loadingDetalle => _loadingDetalle;
  bool get isBusy => _busy;
  ResultadoMensaje? get banner => _banner;
  Map<String, List<String>> get fieldErrors => _fieldErrors;
  List<BultoModel> get bultosEnSesion => List.unmodifiable(_bultosEnSesion);
  List<String> get bultosSinPalletDetectados => _bultosSinPalletDetectados;

  void clearBanner() {
    _banner = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  Future<void> cargarBls({String? query}) async {
    _searchQuery = query?.trim() ?? _searchQuery;
    _loadingList = true;
    _listError = null;
    notifyListeners();

    try {
      final res = await _service.listarBls(query: _searchQuery, page: 1);
      _bls = res.items;
      _currentPage = res.currentPage;
      _hasMore = res.hasMore;
    } on ApiException catch (e) {
      _listError = e.mensaje;
    } finally {
      _loadingList = false;
      notifyListeners();
    }
  }

  Future<void> cargarMasBls() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    notifyListeners();

    try {
      final res = await _service.listarBls(
        query: _searchQuery,
        page: _currentPage + 1,
      );
      _bls = [..._bls, ...res.items];
      _currentPage = res.currentPage;
      _hasMore = res.hasMore;
    } on ApiException catch (e) {
      _listError = e.mensaje;
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> cargarRecepcion(int blId, {bool resetSesion = false}) async {
    _loadingDetalle = true;
    _fieldErrors = const {};
    if (resetSesion) {
      _bultosEnSesion.clear();
      _bultosSinPalletDetectados = const [];
      _banner = null;
    }
    notifyListeners();

    try {
      _recepcion = await _service.obtenerResumen(blId);
      _bultosSinPalletDetectados = const [];
    } on ApiException catch (e) {
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
    } finally {
      _loadingDetalle = false;
      notifyListeners();
    }
  }

  Future<bool> iniciarRecepcion(int blId) async {
    if (_busy) return false;
    _busy = true;
    _banner = null;
    _fieldErrors = const {};
    notifyListeners();

    final key = _uuid.v4();
    try {
      _recepcion = await _service.iniciar(blId, idempotencyKey: key);
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito(
        'Recepción iniciada para el BL ${_recepcion!.numeroBl}.',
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

  Future<BultoRegistroOutcome?> registrarBultos({
    required int blId,
    required String pesoBrutoKg,
    required List<Map<String, dynamic>> lineas,
    int repetir = 1,
    String? pallet,
    String? idempotencyKey,
  }) async {
    if (_busy) return null;
    _busy = true;
    _banner = null;
    _fieldErrors = const {};
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final res = await _service.registrarBultos(
        blId,
        pesoBrutoKg: pesoBrutoKg,
        lineas: lineas,
        repetir: repetir,
        pallet: pallet,
        idempotencyKey: key,
      );

      _recepcion = res.recepcion;
      for (final b in res.bultos.reversed) {
        _bultosEnSesion.removeWhere((x) => x.codigo == b.codigo);
        _bultosEnSesion.insert(0, b);
      }

      await _feedback.playSuccess();
      final printResult = await _printer.printLabels(res.etiquetas);
      _banner = ResultadoMensaje.exito(
        res.bultos.length == 1
            ? 'Bulto ${res.bultos.first.codigo} registrado.'
            : '${res.bultos.length} bultos registrados.',
        detalle: printResult.message,
      );

      return BultoRegistroOutcome(resultado: res, printResult: printResult);
    } on ApiException catch (e) {
      await _feedback.playError();
      _fieldErrors = e.errores;
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<BultoModel?> consultarBulto(String codigo) async {
    if (_busy) return null;
    _busy = true;
    _banner = null;
    notifyListeners();

    try {
      final bulto = await _service.verBulto(codigo);
      _bultosEnSesion.removeWhere((x) => x.codigo == bulto.codigo);
      _bultosEnSesion.insert(0, bulto);
      return bulto;
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<BultoModel?> anularBulto(String codigo) async {
    if (_busy) return null;
    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      final res = await _service.anularBulto(codigo, idempotencyKey: key);
      _recepcion = res.recepcion;
      _bultosEnSesion.removeWhere((x) => x.codigo == res.bulto.codigo);
      _bultosEnSesion.insert(0, res.bulto);
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito('Bulto ${res.bulto.codigo} anulado.');
      return res.bulto;
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> finalizarRecepcion({
    required int blId,
    String? observacion,
    String? idempotencyKey,
  }) async {
    if (_busy) return false;
    _busy = true;
    _banner = null;
    _fieldErrors = const {};
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      _recepcion = await _service.finalizar(
        blId,
        observacion: observacion,
        idempotencyKey: key,
      );
      _bultosSinPalletDetectados = const [];
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito(
        'Recepción del BL ${_recepcion!.numeroBl} finalizada. Mercancía en cuarentena.',
      );
      return true;
    } on ApiException catch (e) {
      await _feedback.playError();
      _fieldErrors = e.errores;
      if (e.codigo == 'BULTOS_SIN_PALLET' && e.datos['bultos'] is List) {
        _bultosSinPalletDetectados =
            (e.datos['bultos'] as List).map((x) => x.toString()).toList();
      }
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<PrintResult> imprimirEtiquetas(List<EtiquetaZpl> etiquetas) {
    return _printer.printLabels(etiquetas);
  }
}
