import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/barra_progreso.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/picking_models.dart';
import '../providers/picking_provider.dart';

/// Listado de órdenes por recoger (`EN PICKING · TUYAS` y `PENDIENTES DE PICKING`).
class OrdenesPendientesPage extends StatefulWidget {
  const OrdenesPendientesPage({super.key});

  @override
  State<OrdenesPendientesPage> createState() => _OrdenesPendientesPageState();
}

class _OrdenesPendientesPageState extends State<OrdenesPendientesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PickingProvider>().cargarOrdenes();
    });
  }

  Future<void> _abrirOrden(int ordenId) async {
    await context.push('/picking/$ordenId');
    if (mounted) {
      context.read<PickingProvider>().cargarOrdenes();
    }
  }

  Future<void> _tomarYContinuar(int ordenId) async {
    final provider = context.read<PickingProvider>();
    final ok = await provider.tomarOrden(ordenId);
    if (ok && mounted) {
      await _abrirOrden(ordenId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PickingProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final enPicking = provider.ordenesEnPicking;
    final pendientes = provider.ordenesPendientes;

    return KosmosScaffold(
      titulo: 'Picking y despacho',
      subtitulo: 'Órdenes por recoger',
      isSending: provider.isBusy,
      extraActions: [
        IconButton(
          tooltip: 'Actualizar órdenes',
          onPressed: isOnline && !provider.loadingList
              ? provider.cargarOrdenes
              : null,
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: Column(
        children: [
          if (provider.listError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: FranjaResultado(
                resultado: ResultadoMensaje.error(provider.listError!),
              ),
            ),
          if (provider.banner != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: FranjaResultado(
                resultado: provider.banner,
                onCerrar: provider.clearBanner,
              ),
            ),
          Expanded(
            child: provider.loadingList
                ? const IndicadorCarga(mensaje: 'Consultando órdenes de salida...')
                : provider.ordenes.isEmpty
                    ? EstadoVacio(
                        titulo: 'No hay órdenes pendientes de picking',
                        subtitulo:
                            'Las órdenes disponibles o asignadas a su usuario aparecerán aquí.',
                        icono: Icons.local_shipping_outlined,
                        accionTexto: 'Actualizar',
                        onAccion: isOnline ? provider.cargarOrdenes : null,
                      )
                    : RefreshIndicator(
                        onRefresh: provider.cargarOrdenes,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            if (enPicking.isNotEmpty) ...[
                              const _SeccionHeader(
                                titulo: 'EN PICKING · TUYAS',
                                color: KosmosColors.warning,
                              ),
                              const SizedBox(height: 8),
                              ...enPicking.map(
                                (o) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _OrdenCard(
                                    orden: o,
                                    isOnline: isOnline,
                                    isBusy: provider.isBusy,
                                    onContinuar: () => _abrirOrden(o.id),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (pendientes.isNotEmpty) ...[
                              const _SeccionHeader(
                                titulo: 'PENDIENTES DE PICKING',
                                color: KosmosColors.infoText,
                              ),
                              const SizedBox(height: 8),
                              ...pendientes.map(
                                (o) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _OrdenCard(
                                    orden: o,
                                    isOnline: isOnline,
                                    isBusy: provider.isBusy,
                                    onVerDetalle: () => _abrirOrden(o.id),
                                    onTomarYContinuar: () =>
                                        _tomarYContinuar(o.id),
                                  ),
                                ),
                              ),
                            ],
                            if (provider.hasMore)
                              BotonGrande(
                                texto: 'Cargar más órdenes',
                                variante: BotonVariante.secundario,
                                loading: provider.loadingMore,
                                onPressed: isOnline
                                    ? provider.cargarMasOrdenes
                                    : null,
                              ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _SeccionHeader extends StatelessWidget {
  const _SeccionHeader({required this.titulo, required this.color});

  final String titulo;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      titulo,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.7,
        color: color,
      ),
    );
  }
}

class _OrdenCard extends StatelessWidget {
  const _OrdenCard({
    required this.orden,
    required this.isOnline,
    required this.isBusy,
    this.onContinuar,
    this.onVerDetalle,
    this.onTomarYContinuar,
  });

  final OrdenSalida orden;
  final bool isOnline;
  final bool isBusy;
  final VoidCallback? onContinuar;
  final VoidCallback? onVerDetalle;
  final VoidCallback? onTomarYContinuar;

  @override
  Widget build(BuildContext context) {
    final liberadaConAvance =
        orden.estaPendiente && orden.avance.lineasCompletas > 0;

    return TarjetaInfo(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  orden.consecutivo,
                  style: KosmosTypography.mono(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              BadgeEstado.porEstado(orden.estado),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${orden.cliente.codigoCorto} · ${orden.cliente.razonSocial}',
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: KosmosColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Destino: ${orden.destinatario}',
            style: const TextStyle(
              fontSize: 15,
              color: KosmosColors.textSecondary,
            ),
          ),
          if (orden.fechaEstimada != null) ...[
            const SizedBox(height: 4),
            Text(
              'Fecha estimada: ${KosmosFormatters.fechaHora(orden.fechaEstimada, incluirHora: false)}',
              style: const TextStyle(
                fontSize: 14,
                color: KosmosColors.textSecondary,
              ),
            ),
          ],
          if (liberadaConAvance) ...[
            const SizedBox(height: 6),
            const BadgeEstado(
              texto: 'Liberada · conserva avance previo',
              backgroundColor: KosmosColors.warningBg,
              textColor: KosmosColors.warning,
            ),
          ],
          const SizedBox(height: 10),
          BarraProgreso(
            etiqueta: 'Líneas confirmadas',
            actual: orden.avance.lineasCompletas,
            total: orden.avance.lineasTotal,
          ),
          const SizedBox(height: 12),
          if (orden.estaEnPicking)
            BotonGrande(
              texto: 'Continuar',
              icono: Icons.play_arrow,
              onPressed: isOnline ? onContinuar : null,
            )
          else
            Row(
              children: [
                Expanded(
                  child: BotonGrande(
                    texto: 'Ver detalle',
                    variante: BotonVariante.secundario,
                    onPressed: isOnline ? onVerDetalle : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BotonGrande(
                    texto: 'Tomar y continuar',
                    loading: isBusy,
                    onPressed: isOnline ? onTomarYContinuar : null,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
