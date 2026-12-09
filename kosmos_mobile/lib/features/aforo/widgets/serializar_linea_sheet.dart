import 'package:flutter/material.dart';

import '../../../core/printing/zpl_printer_service.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../theme/app_theme.dart';
import '../models/aforo_models.dart';

/// Muestra los seriales generados por el servidor y permite reimprimir sus ZPL sin regenerarlos.
class SerializarLineaSheet extends StatefulWidget {
  const SerializarLineaSheet({
    super.key,
    required this.resultado,
    required this.initialPrintResult,
    required this.printer,
  });

  final GenerarSerialesResultado resultado;
  final PrintResult initialPrintResult;
  final ZplPrinterPort printer;

  static Future<void> mostrar(
    BuildContext context, {
    required GenerarSerialesResultado resultado,
    required PrintResult initialPrintResult,
    required ZplPrinterPort printer,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SerializarLineaSheet(
        resultado: resultado,
        initialPrintResult: initialPrintResult,
        printer: printer,
      ),
    );
  }

  @override
  State<SerializarLineaSheet> createState() => _SerializarLineaSheetState();
}

class _SerializarLineaSheetState extends State<SerializarLineaSheet> {
  late PrintResult _printResult;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _printResult = widget.initialPrintResult;
  }

  Future<void> _reintentar() async {
    setState(() => _retrying = true);
    final etiquetas =
        widget.resultado.seriales.map((s) => s.toEtiqueta()).toList();
    final res = await widget.printer.printLabels(etiquetas);
    if (mounted) {
      setState(() {
        _retrying = false;
        _printResult = res;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.resultado;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Seriales generados (${res.total})',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                'SKU: ${res.sku}',
                style: KosmosTypography.mono(
                  fontSize: 15,
                  color: KosmosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              FranjaResultado(
                resultado: _printResult.success
                    ? ResultadoMensaje.exito(_printResult.message)
                    : ResultadoMensaje.advertencia(
                        _printResult.message,
                        detalle:
                            'Los seriales ya están guardados en el servidor. Puede reintentar la impresión sin regenerarlos.',
                      ),
              ),
              const SizedBox(height: 12),
              Container(
                constraints: const BoxConstraints(maxHeight: 240),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KosmosColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: KosmosColors.border),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: res.seriales.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, idx) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      res.seriales[idx].codigo,
                      style: KosmosTypography.mono(fontSize: 15),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (!_printResult.success) ...[
                BotonGrande(
                  texto: 'Reintentar impresión',
                  icono: Icons.print,
                  variante: BotonVariante.secundario,
                  loading: _retrying,
                  onPressed: _reintentar,
                ),
                const SizedBox(height: 10),
              ],
              BotonGrande(
                texto: 'Cerrar',
                onPressed: _retrying ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
