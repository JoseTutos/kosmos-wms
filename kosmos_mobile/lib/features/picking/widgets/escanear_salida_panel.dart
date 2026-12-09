import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/area_escaneo.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/picking_models.dart';

/// Panel derecho de picking (referencia: maqueta C): toma de orden, escaneo, historial en memoria y finalizar.
class EscanearSalidaPanel extends StatelessWidget {
  const EscanearSalidaPanel({
    super.key,
    required this.orden,
    required this.isOnline,
    required this.isBusy,
    required this.banner,
    required this.palletMixtoBultos,
    required this.lineasSeleccion,
    required this.historial,
    required this.onTomarOrden,
    required this.onScanCode,
    required this.onSelectLineaParcial,
    required this.onFinalizar,
    required this.onClearBanner,
    this.onRestoreScannerFocus,
  });

  final OrdenSalida orden;
  final bool isOnline;
  final bool isBusy;
  final ResultadoMensaje? banner;
  final List<String> palletMixtoBultos;
  final List<OrdenLinea> lineasSeleccion;
  final List<HistorialEscaneoItem> historial;
  final VoidCallback onTomarOrden;
  final ValueChanged<String> onScanCode;
  final ValueChanged<OrdenLinea> onSelectLineaParcial;
  final VoidCallback onFinalizar;
  final VoidCallback onClearBanner;
  final VoidCallback? onRestoreScannerFocus;

  @override
  Widget build(BuildContext context) {
    final avance = orden.avance;
    final lineasCortas = avance.lineasCortas ?? 0;
    final faltantes = avance.lineasTotal - avance.lineasCompletas;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null) ...[
          FranjaResultado(
            resultado: banner,
            onCerrar: onClearBanner,
          ),
          const SizedBox(height: 12),
        ],
        if (orden.estaPendiente)
          TarjetaInfo(
            borderColor: KosmosColors.primaryBlue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Orden pendiente de asignación',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: KosmosColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tome la orden antes de iniciar el escaneo de pallets, bultos o seriales.',
                  style: TextStyle(
                    fontSize: 15,
                    color: KosmosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                BotonGrande(
                  texto: 'Tomar orden',
                  icono: Icons.assignment_turned_in_outlined,
                  loading: isBusy,
                  onPressed: isOnline ? onTomarOrden : null,
                ),
              ],
            ),
          )
        else ...[
          AreaEscaneo(
            titulo: 'Escanear pallet, bulto o serial',
            hint: 'PLT-..., BUL-... o SKU-0000',
            enabled: isOnline && orden.estaEnPicking,
            isSending: isBusy,
            onSubmitCode: onScanCode,
            onRestoreScannerFocus: onRestoreScannerFocus,
          ),
          if (palletMixtoBultos.isNotEmpty) ...[
            const SizedBox(height: 12),
            TarjetaInfo(
              borderColor: KosmosColors.warning,
              backgroundColor: KosmosColors.warningBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pallet mixto: escanee los bultos de la orden uno por uno',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: KosmosColors.warning,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: palletMixtoBultos
                        .map(
                          (b) => Chip(
                            label: Text(
                              b,
                              style: KosmosTypography.mono(fontSize: 13.5),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ],
          if (lineasSeleccion.isNotEmpty) ...[
            const SizedBox(height: 12),
            TarjetaInfo(
              borderColor: KosmosColors.primaryBlue,
              backgroundColor: KosmosColors.infoBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Seleccione la acción para las líneas del bulto:',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: KosmosColors.infoText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...lineasSeleccion.map((l) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        tileColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(color: KosmosColors.border),
                        ),
                        title: Text(
                          '${l.sku} · ${l.tipo}',
                          style: KosmosTypography.mono(fontSize: 14.5),
                        ),
                        subtitle: Text(
                          l.esParcial
                              ? 'Solicitada: ${KosmosFormatters.cantidad(l.solicitada, unidad: l.unidad)} · Confirmada: ${KosmosFormatters.cantidad(l.confirmada, unidad: l.unidad)}'
                              : 'Escanee cada serial pendiente para completar esta línea.',
                        ),
                        trailing: l.esParcial
                            ? ElevatedButton(
                                onPressed: isOnline && !isBusy
                                    ? () => onSelectLineaParcial(l)
                                    : null,
                                child: const Text('Cantidad'),
                              )
                            : const Icon(Icons.qr_code),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          TarjetaInfo(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!avance.puedeFinalizar) ...[
                  FranjaResultado(
                    resultado: ResultadoMensaje.advertencia(
                      lineasCortas > 0
                          ? 'Hay $lineasCortas línea(s) corta(s). El Supervisor debe autorizar el cierre parcial desde la web.'
                          : 'Faltan $faltantes línea(s) por completar antes de finalizar el despacho.',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                BotonGrande(
                  texto: 'Finalizar despacho',
                  icono: Icons.local_shipping_outlined,
                  variante: BotonVariante.exito,
                  loading: isBusy,
                  onPressed: isOnline &&
                          orden.estaEnPicking &&
                          avance.puedeFinalizar
                      ? onFinalizar
                      : null,
                ),
              ],
            ),
          ),
          if (historial.isNotEmpty) ...[
            const SizedBox(height: 12),
            TarjetaInfo(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Últimos escaneos (en sesión)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: KosmosColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...historial.take(8).map(
                        (h) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                h.esExito
                                    ? Icons.check_circle_outline
                                    : Icons.error_outline,
                                size: 18,
                                color: h.esExito
                                    ? KosmosColors.success
                                    : KosmosColors.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      h.codigo,
                                      style: KosmosTypography.mono(fontSize: 14),
                                    ),
                                    Text(
                                      h.mensaje,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: KosmosColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}
