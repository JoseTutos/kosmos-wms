import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/picking_models.dart';
import '../providers/picking_provider.dart';

/// Pantalla de confirmación de despacho finalizado y acceso a la Nota de Entrega PDF (`CUS-014`).
class DespachoFinalizadoPage extends StatefulWidget {
  const DespachoFinalizadoPage({super.key, required this.ordenId});

  final int ordenId;

  @override
  State<DespachoFinalizadoPage> createState() => _DespachoFinalizadoPageState();
}

class _DespachoFinalizadoPageState extends State<DespachoFinalizadoPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<PickingProvider>();
      if (provider.orden == null || provider.orden!.id != widget.ordenId) {
        provider.cargarOrden(widget.ordenId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PickingProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final orden = provider.orden;

    return KosmosScaffold(
      titulo: 'Despacho confirmado',
      showBack: false,
      body: orden == null
          ? const IndicadorCarga(mensaje: 'Cargando resumen del despacho...')
          : !orden.estaDespachada
              ? EstadoVacio(
                  titulo: 'Esta orden aún no está despachada',
                  subtitulo: 'Estado actual: ${orden.estadoEtiqueta}',
                  accionTexto: 'Volver a la orden',
                  onAccion: () => context.go('/picking/${orden.id}'),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: KosmosColors.success,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.check_circle_outline,
                                  color: Colors.white,
                                  size: 48,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Orden despachada',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  orden.consecutivo,
                                  style: KosmosTypography.mono(
                                    fontSize: 20,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Fecha y hora: ${KosmosFormatters.fechaHora(orden.despachadoAt)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          TarjetaInfo(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${orden.cliente.codigoCorto} · ${orden.cliente.razonSocial}',
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Destinatario: ${orden.destinatario}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: KosmosColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Nota de Entrega: NOTA-${orden.consecutivo}.pdf',
                                  style: KosmosTypography.mono(
                                    fontSize: 14.5,
                                    color: KosmosColors.infoText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (orden.bls != null)
                            ...orden.bls!.map(
                              (bl) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _ResumenBlCard(bl: bl),
                              ),
                            ),
                          const SizedBox(height: 4),
                          FranjaResultado(
                            resultado: ResultadoMensaje.advertencia(
                              'El despacho es irreversible. Cualquier corrección posterior solo puede realizarse mediante ajuste autorizado (CUS-019).',
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (orden.notaDisponible) ...[
                            BotonGrande(
                              texto: 'Ver Nota de Entrega',
                              icono: Icons.picture_as_pdf_outlined,
                              onPressed: isOnline
                                  ? () => context
                                      .push('/picking/${orden.id}/nota')
                                  : null,
                            ),
                            const SizedBox(height: 10),
                          ],
                          BotonGrande(
                            texto: 'Volver a las órdenes',
                            icono: Icons.list_alt,
                            variante: BotonVariante.secundario,
                            onPressed: () => context.go('/picking'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _ResumenBlCard extends StatelessWidget {
  const _ResumenBlCard({required this.bl});

  final OrdenBlTarjeta bl;

  @override
  Widget build(BuildContext context) {
    final serialesCount = bl.lineas.fold<int>(
      0,
      (sum, l) =>
          sum + (l.seriales?.where((s) => s.confirmado).length ?? 0),
    );

    return TarjetaInfo(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'BL ${bl.numeroBl}',
                style: KosmosTypography.mono(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (serialesCount > 0)
                Text(
                  '$serialesCount seriales',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: KosmosColors.infoText,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...bl.lineas.map((l) {
            final seriales = l.seriales
                    ?.where((s) => s.confirmado)
                    .map((s) => s.codigo)
                    .toList() ??
                const <String>[];
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${l.bulto} · ${l.sku}',
                          style: KosmosTypography.mono(fontSize: 14.5),
                        ),
                      ),
                      Text(
                        KosmosFormatters.cantidad(
                          l.confirmada,
                          unidad: l.unidad,
                        ),
                        style: KosmosTypography.mono(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: KosmosColors.success,
                        ),
                      ),
                    ],
                  ),
                  if (seriales.isNotEmpty)
                    Text(
                      'Seriales: ${seriales.join(', ')}',
                      style: KosmosTypography.mono(
                        fontSize: 12.5,
                        color: KosmosColors.textSecondary,
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
