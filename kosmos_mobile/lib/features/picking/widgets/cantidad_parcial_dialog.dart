import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/selector_numerico.dart';
import '../../../theme/app_theme.dart';
import '../models/picking_models.dart';
import '../providers/picking_provider.dart';

/// Diálogo modal para confirmar o corregir cantidad en una línea `PARCIAL` (`POST /picking/{orden}/confirmar`).
class CantidadParcialDialog extends StatefulWidget {
  const CantidadParcialDialog({
    super.key,
    required this.ordenId,
    required this.linea,
  });

  final int ordenId;
  final OrdenLinea linea;

  static Future<bool> mostrar(
    BuildContext context, {
    required int ordenId,
    required OrdenLinea linea,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CantidadParcialDialog(ordenId: ordenId, linea: linea),
    );
    return res ?? false;
  }

  @override
  State<CantidadParcialDialog> createState() => _CantidadParcialDialogState();
}

class _CantidadParcialDialogState extends State<CantidadParcialDialog> {
  late final TextEditingController _cantidadCtrl;
  String? _localError;
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    final initial = KosmosFormatters.parseDouble(widget.linea.confirmada) > 0
        ? widget.linea.confirmada
        : (widget.linea.cantidadSugerida ?? widget.linea.solicitada);
    _cantidadCtrl = TextEditingController(
      text: KosmosFormatters.cantidad(initial).replaceAll(',', '.'),
    );
  }

  @override
  void dispose() {
    _cantidadCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    setState(() => _localError = null);

    final apiStr = KosmosFormatters.toApiDecimal(_cantidadCtrl.text);
    final qty = double.tryParse(apiStr);
    final solicitada = KosmosFormatters.parseDouble(widget.linea.solicitada);

    if (qty == null || qty <= 0) {
      setState(() => _localError = 'La cantidad debe ser mayor que 0.');
      return;
    }
    if (qty > solicitada) {
      setState(
        () => _localError =
            'No puede recoger más de lo solicitado (${KosmosFormatters.cantidad(widget.linea.solicitada, unidad: widget.linea.unidad)}).',
      );
      return;
    }
    if (widget.linea.esEntero && qty != qty.roundToDouble()) {
      setState(
        () => _localError =
            'Este producto es UND: ingrese una cantidad entera.',
      );
      return;
    }

    _idempotencyKey ??= const Uuid().v4();
    final ok = await context.read<PickingProvider>().confirmarCantidadParcial(
          ordenId: widget.ordenId,
          detalleId: widget.linea.id,
          cantidad: apiStr,
          idempotencyKey: _idempotencyKey,
        );

    if (ok && mounted) {
      _idempotencyKey = null;
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PickingProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final l = widget.linea;
    final solicitadaMax = KosmosFormatters.parseDouble(l.solicitada);
    final currentNum =
        double.tryParse(_cantidadCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final seraCorta = currentNum > 0 && currentNum < solicitadaMax;

    return AlertDialog(
      title: Text(
        'Confirmar cantidad · ${l.bulto}',
        style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${l.sku} · ${l.descripcion}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Ubicación: ${l.bodega ?? '-'} / ${l.ubicacion ?? '-'} · Pallet ${l.pallet ?? '-'}',
                style: KosmosTypography.mono(
                  fontSize: 14,
                  color: KosmosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: KosmosColors.background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Cantidad solicitada:',
                      style: TextStyle(fontSize: 15),
                    ),
                    Text(
                      KosmosFormatters.cantidad(l.solicitada, unidad: l.unidad),
                      style: KosmosTypography.mono(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SelectorNumerico(
                controller: _cantidadCtrl,
                label: 'Cantidad que recoge',
                entero: l.esEntero,
                min: 0,
                max: solicitadaMax,
                step: 1,
                unidad: l.unidad,
                enabled: !provider.isBusy,
                onChanged: (_) => setState(() {}),
              ),
              if (_localError != null) ...[
                const SizedBox(height: 10),
                FranjaResultado(
                  resultado: ResultadoMensaje.error(_localError!),
                ),
              ],
              if (seraCorta) ...[
                const SizedBox(height: 10),
                FranjaResultado(
                  resultado: ResultadoMensaje.advertencia(
                    'Cantidad menor a la solicitada: la línea quedará corta y requerirá autorización de cierre parcial del Supervisor en la web.',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed:
              provider.isBusy ? null : () => Navigator.of(context).pop(false),
          style: OutlinedButton.styleFrom(minimumSize: const Size(110, 52)),
          child: const Text('Cancelar'),
        ),
        BotonGrande(
          texto: 'Confirmar',
          expand: false,
          loading: provider.isBusy,
          onPressed: isOnline ? _confirmar : null,
        ),
      ],
    );
  }
}
