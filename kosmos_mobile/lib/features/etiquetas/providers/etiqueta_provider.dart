import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/models/escaneo_resultado.dart';
import '../../../core/printing/etiqueta_model.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../core/scanner/feedback_service.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../home/services/escaneo_service.dart';
import '../models/motivo_reimpresion.dart';
import '../services/etiqueta_service.dart';

class EtiquetaProvider extends ChangeNotifier {
  EtiquetaProvider({
    required EtiquetaServicePort etiquetaService,
    required EscaneoServicePort escaneoService,
    required ZplPrinterPort printer,
    required FeedbackPort feedback,
  })  : _etiquetaService = etiquetaService,
        _escaneoService = escaneoService,
        _printer = printer,
        _feedback = feedback;

  static const _uuid = Uuid();

  final EtiquetaServicePort _etiquetaService;
  final EscaneoServicePort _escaneoService;
  final ZplPrinterPort _printer;
  final FeedbackPort _feedback;

  EscaneoResultado? _identificado;
  MotivoReimpresion? _motivo;
  String _detalle = '';
  bool _busy = false;
  bool _motivoRequeridoPorServidor = false;
  ResultadoMensaje? _banner;
  EtiquetaZpl? _ultimaEtiqueta;
  PrintResult? _ultimoPrintResult;

  EscaneoResultado? get identificado => _identificado;
  MotivoReimpresion? get motivo => _motivo;
  String get detalle => _detalle;
  bool get isBusy => _busy;
  bool get motivoRequeridoPorServidor => _motivoRequeridoPorServidor;
  ResultadoMensaje? get banner => _banner;
  EtiquetaZpl? get ultimaEtiqueta => _ultimaEtiqueta;
  PrintResult? get ultimoPrintResult => _ultimoPrintResult;

  bool get esTipoPermitido =>
      _identificado != null &&
      (_identificado!.isBulto || _identificado!.isPallet);

  void setMotivo(MotivoReimpresion? motivo) {
    _motivo = motivo;
    if (motivo != null) {
      _motivoRequeridoPorServidor = false;
    }
    notifyListeners();
  }

  void setDetalle(String value) {
    _detalle = value;
    notifyListeners();
  }

  void reset() {
    _identificado = null;
    _motivo = null;
    _detalle = '';
    _motivoRequeridoPorServidor = false;
    _banner = null;
    _ultimaEtiqueta = null;
    _ultimoPrintResult = null;
    notifyListeners();
  }

  Future<void> identificarCodigo(String codigo) async {
    if (_busy) return;
    _busy = true;
    _banner = null;
    _ultimaEtiqueta = null;
    _ultimoPrintResult = null;
    _motivoRequeridoPorServidor = false;
    notifyListeners();

    try {
      final res = await _escaneoService.identificar(codigo);
      if (!res.isBulto && !res.isPallet) {
        _identificado = null;
        await _feedback.playError();
        _banner = ResultadoMensaje.error(
          'En la aplicación móvil solo se reimprimen etiquetas de bulto o pallet (${res.tipo}).',
          codigo: 'ETIQUETA_TIPO_NO_PERMITIDO',
        );
      } else {
        _identificado = res;
        await _feedback.playSuccess();
      }
    } on ApiException catch (e) {
      _identificado = null;
      await _feedback.playError();
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> reimprimir({String? idempotencyKey}) async {
    final item = _identificado;
    if (item == null || !esTipoPermitido || _busy) return false;

    if (_motivo == MotivoReimpresion.otro && _detalle.trim().isEmpty) {
      _banner = ResultadoMensaje.error(
        'Indique el detalle cuando el motivo sea Otro.',
        codigo: 'VALIDACION',
      );
      notifyListeners();
      return false;
    }

    _busy = true;
    _banner = null;
    notifyListeners();

    final key = idempotencyKey ?? _uuid.v4();
    try {
      final etiqueta = await _etiquetaService.reimprimir(
        tipo: item.tipo,
        codigo: item.codigo,
        motivo: _motivo,
        detalle: _detalle,
        idempotencyKey: key,
      );
      _ultimaEtiqueta = etiqueta;
      await _feedback.playSuccess();

      final printResult = await _printer.printLabel(etiqueta);
      _ultimoPrintResult = printResult;
      _banner = printResult.success
          ? ResultadoMensaje.exito(
              'Etiqueta ${etiqueta.codigo} reimpresa.',
              detalle: printResult.message,
            )
          : ResultadoMensaje.advertencia(
              'Etiqueta autorizada en servidor, pero falló la impresora.',
              detalle: printResult.message,
            );
      return true;
    } on ApiException catch (e) {
      await _feedback.playError();
      if (e.codigo == 'MOTIVO_REIMPRESION_REQUERIDO') {
        _motivoRequeridoPorServidor = true;
      }
      _banner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> reintentarImpresionLocal() async {
    final etiqueta = _ultimaEtiqueta;
    if (etiqueta == null || _busy) return;
    _busy = true;
    notifyListeners();
    try {
      final printResult = await _printer.printLabel(etiqueta);
      _ultimoPrintResult = printResult;
      _banner = printResult.success
          ? ResultadoMensaje.exito(
              'Etiqueta ${etiqueta.codigo} enviada a la impresora.',
              detalle: printResult.message,
            )
          : ResultadoMensaje.advertencia(
              'Fallo al conectar con la impresora.',
              detalle: printResult.message,
            );
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
