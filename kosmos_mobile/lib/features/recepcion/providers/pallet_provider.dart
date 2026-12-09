import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/printing/etiqueta_model.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../core/scanner/feedback_service.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../models/recepcion_models.dart';
import '../services/recepcion_service.dart';

class CrearPalletOutcome {
  const CrearPalletOutcome({
    required this.pallet,
    required this.etiqueta,
    required this.printResult,
  });

  final PalletModel pallet;
  final EtiquetaZpl etiqueta;
  final PrintResult printResult;
}

class PalletProvider extends ChangeNotifier {
  PalletProvider({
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

  PalletModel? _pallet;
  bool _loading = false;
  bool _busy = false;
  ResultadoMensaje? _banner;
  final List<PalletModel> _palletsEnSesion = [];

  PalletModel? get pallet => _pallet;
  bool get loading => _loading;
  bool get isBusy => _busy;
  ResultadoMensaje? get banner => _banner;
  List<PalletModel> get palletsEnSesion => List.unmodifiable(_palletsEnSesion);

  void clearBanner() {
    _banner = null;
    notifyListeners();
  }

  Future<CrearPalletOutcome?> crearPallet(int blId) async {
    if (_busy) return null;
    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      final res = await _service.crearPallet(blId, idempotencyKey: key);
      _pallet = res.pallet;
      _rememberPallet(res.pallet);

      await _feedback.playSuccess();
      final printResult = await _printer.printLabel(res.etiqueta);
      _banner = ResultadoMensaje.exito(
        'Pallet ${res.pallet.codigo} creado.',
        detalle: printResult.message,
      );
      return CrearPalletOutcome(
        pallet: res.pallet,
        etiqueta: res.etiqueta,
        printResult: printResult,
      );
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> cargarPallet(String codigo) async {
    if (_busy) return false;
    _loading = true;
    _banner = null;
    notifyListeners();

    try {
      final loaded = await _service.verPallet(codigo);
      _pallet = loaded;
      _rememberPallet(loaded);
      return true;
    } on ApiException catch (e) {
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> agregarBulto(String bultoCodigo) async {
    final current = _pallet;
    if (current == null || _busy) return false;

    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      final updated = await _service.agregarBultoAPallet(
        current.codigo,
        bultoCodigo,
        idempotencyKey: key,
      );
      _pallet = updated;
      _rememberPallet(updated);
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito(
        'Bulto ${bultoCodigo.trim().toUpperCase()} asociado al pallet ${updated.codigo}.',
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

  Future<bool> retirarBulto(String bultoCodigo) async {
    final current = _pallet;
    if (current == null || _busy) return false;

    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      final updated = await _service.retirarBultoDePallet(
        current.codigo,
        bultoCodigo,
        idempotencyKey: key,
      );
      _pallet = updated;
      _rememberPallet(updated);
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito(
        'Bulto $bultoCodigo retirado del pallet ${updated.codigo}.',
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

  Future<bool> cerrarPallet() async {
    final current = _pallet;
    if (current == null || _busy) return false;

    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      final updated =
          await _service.cerrarPallet(current.codigo, idempotencyKey: key);
      _pallet = updated;
      _rememberPallet(updated);
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito('Pallet ${updated.codigo} cerrado.');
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

  Future<bool> reabrirPallet() async {
    final current = _pallet;
    if (current == null || _busy) return false;

    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      final updated =
          await _service.reabrirPallet(current.codigo, idempotencyKey: key);
      _pallet = updated;
      _rememberPallet(updated);
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito('Pallet ${updated.codigo} reabierto.');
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

  Future<bool> eliminarPallet() async {
    final current = _pallet;
    if (current == null || _busy) return false;

    _busy = true;
    _banner = null;
    notifyListeners();

    final key = _uuid.v4();
    try {
      await _service.eliminarPallet(current.codigo, idempotencyKey: key);
      _palletsEnSesion.removeWhere((p) => p.codigo == current.codigo);
      final removedCode = current.codigo;
      _pallet = null;
      await _feedback.playSuccess();
      _banner = ResultadoMensaje.exito('Pallet vacío $removedCode eliminado.');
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

  void _rememberPallet(PalletModel p) {
    _palletsEnSesion.removeWhere((x) => x.codigo == p.codigo);
    _palletsEnSesion.insert(0, p);
  }
}
