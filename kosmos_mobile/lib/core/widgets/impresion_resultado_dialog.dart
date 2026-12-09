import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../printing/etiqueta_model.dart';
import '../printing/zpl_printer_service.dart';
import 'boton_grande.dart';
import 'franja_resultado.dart';

/// Muestra la confirmación del registro guardado en Laravel y el resultado de impresión ZPL.
/// Si la impresora falla, el registro sigue guardado y permite reintentar solo la impresión TCP.
class ImpresionResultadoDialog extends StatefulWidget {
  const ImpresionResultadoDialog({
    super.key,
    required this.titulo,
    required this.mensajeGuardado,
    required this.etiquetas,
    required this.initialPrintResult,
    required this.printer,
  });

  final String titulo;
  final String mensajeGuardado;
  final List<EtiquetaZpl> etiquetas;
  final PrintResult initialPrintResult;
  final ZplPrinterPort printer;

  static Future<void> mostrar(
    BuildContext context, {
    required String titulo,
    required String mensajeGuardado,
    required List<EtiquetaZpl> etiquetas,
    required PrintResult initialPrintResult,
    required ZplPrinterPort printer,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ImpresionResultadoDialog(
        titulo: titulo,
        mensajeGuardado: mensajeGuardado,
        etiquetas: etiquetas,
        initialPrintResult: initialPrintResult,
        printer: printer,
      ),
    );
  }

  @override
  State<ImpresionResultadoDialog> createState() =>
      _ImpresionResultadoDialogState();
}

class _ImpresionResultadoDialogState extends State<ImpresionResultadoDialog> {
  late PrintResult _printResult;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _printResult = widget.initialPrintResult;
  }

  Future<void> _retryPrint() async {
    setState(() => _retrying = true);
    final result = await widget.printer.printLabels(widget.etiquetas);
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _printResult = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.titulo,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FranjaResultado(
                resultado: ResultadoMensaje.exito(widget.mensajeGuardado),
              ),
              const SizedBox(height: 12),
              if (widget.etiquetas.isNotEmpty) ...[
                const Text(
                  'Códigos asignados:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: KosmosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.etiquetas
                      .take(12)
                      .map(
                        (e) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: KosmosColors.background,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: KosmosColors.border),
                          ),
                          child: Text(
                            e.codigo,
                            style: KosmosTypography.mono(fontSize: 13.5),
                          ),
                        ),
                      )
                      .toList(),
                ),
                if (widget.etiquetas.length > 12)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '... y ${widget.etiquetas.length - 12} más',
                      style: const TextStyle(
                        fontSize: 13,
                        color: KosmosColors.textSecondary,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
              FranjaResultado(
                resultado: _printResult.success
                    ? ResultadoMensaje.exito(_printResult.message)
                    : ResultadoMensaje.advertencia(
                        _printResult.message,
                        detalle:
                            'El registro ya quedó guardado en el servidor. Puede reintentar la impresión sin duplicar el registro.',
                      ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (!_printResult.success && widget.etiquetas.isNotEmpty)
          BotonGrande(
            texto: 'Reintentar impresión',
            icono: Icons.print,
            variante: BotonVariante.secundario,
            loading: _retrying,
            onPressed: _retryPrint,
          ),
        if (!_printResult.success && widget.etiquetas.isNotEmpty)
          const SizedBox(height: 8),
        BotonGrande(
          texto: 'Continuar',
          onPressed: _retrying ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
