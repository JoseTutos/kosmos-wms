import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/barra_progreso.dart';
import '../../../core/widgets/dialogo_confirmar.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/panel_responsive.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/picking_models.dart';
import '../providers/picking_provider.dart';
import '../widgets/cantidad_parcial_dialog.dart';
import '../widgets/escanear_salida_panel.dart';
import '../widgets/seriales_counter.dart';

/// Ruta de picking por BL + escaneo de mercancía (`CUS-014`, maqueta C).
class OrdenPorBlPage extends StatefulWidget {
  const OrdenPorBlPage({super.key, required this.ordenId});

  final int ordenId;

  @override
  State<OrdenPorBlPage> createState() => _OrdenPorBlPageState();
}

class _OrdenPorBlPageState extends State<OrdenPorBlPage> {
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();
  String? _finalizarKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<PickingProvider>()
          .cargarOrden(widget.ordenId, resetHistorial: true);
    });
  }

  Future<void> _escanear(String code) async {
    final provider = context.read<PickingProvider>();
    final res = await provider.escanearCodigo(widget.ordenId, code);
    if (!mounted) return;

    if (res != null && res.esSeleccionar) {
      final parciales = res.lineas.where((l) => l.esParcial).toList();
      if (parciales.length == 1 && res.lineas.length == 1) {
        await CantidadParcialDialog.mostrar(
          context,
          ordenId: widget.ordenId,
          linea: parciales.first,
        );
      }
    }
    _scannerKey.currentState?.forceScannerFocus();
  }

  Future<void> _abrirCantidadParcial(OrdenLinea linea) async {
    await CantidadParcialDialog.mostrar(
      context,
      ordenId: widget.ordenId,
      linea: linea,
    );
    _scannerKey.currentState?.forceScannerFocus();
  }

  Future<void> _finalizarDespacho(OrdenSalida orden) async {
    final ok = await DialogoConfirmar.mostrar(
      context,
      titulo: 'Finalizar despacho ${orden.consecutivo}',
      mensaje:
          'Esta operación es irreversible (RS-69). Se descontará el inventario y se emitirá la Nota de Entrega oficial.',
      confirmarTexto: 'Confirmar despacho',
    );
    if (!ok || !mounted) return;

    _finalizarKey ??= const Uuid().v4();
    final despachada = await context
        .read<PickingProvider>()
        .finalizarDespacho(orden.id, idempotencyKey: _finalizarKey);

    if (despachada != null && mounted) {
      _finalizarKey = null;
      context.go('/picking/${despachada.id}/finalizado');
    } else {
      _scannerKey.currentState?.forceScannerFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PickingProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final orden = provider.orden;

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline && orden != null && orden.estaEnPicking,
      isBusy: provider.isBusy,
      onScan: _escanear,
      child: KosmosScaffold(
        titulo: orden != null ? orden.consecutivo : 'Orden de picking',
        subtitulo: orden != null
            ? '${orden.cliente.codigoCorto} · ${orden.destinatario}'
            : null,
        isSending: provider.isBusy,
        extraActions: [
          IconButton(
            tooltip: 'Actualizar estado desde el servidor',
            onPressed: isOnline && !provider.loadingOrden
                ? () => provider.cargarOrden(widget.ordenId)
                : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
        body: provider.loadingOrden && orden == null
            ? const IndicadorCarga(mensaje: 'Cargando ruta de picking...')
            : orden == null
                ? EstadoVacio(
                    titulo: 'No se pudo cargar la orden',
                    subtitulo: provider.banner?.mensaje,
                    accionTexto: 'Reintentar',
                    onAccion: () => provider.cargarOrden(widget.ordenId),
                  )
                : orden.estaDespachada
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FranjaResultado(
                                resultado: ResultadoMensaje.exito(
                                  'La orden ${orden.consecutivo} ya fue despachada (${orden.estadoEtiqueta}).',
                                ),
                                accionTexto: 'Ver resumen y Nota',
                                onAccion: () => context
                                    .go('/picking/${orden.id}/finalizado'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : PanelResponsive(
                        leftFlex: 6,
                        rightFlex: 5,
                        leftPanel: _buildRutaPanel(
                          orden,
                          isOnline,
                        ),
                        rightPanel: EscanearSalidaPanel(
                          orden: orden,
                          isOnline: isOnline,
                          isBusy: provider.isBusy,
                          banner: provider.banner,
                          palletMixtoBultos: provider.palletMixtoBultos,
                          lineasSeleccion: provider.lineasSeleccion,
                          historial: provider.historialEscaneos,
                          onTomarOrden: () => provider.tomarOrden(orden.id),
                          onScanCode: _escanear,
                          onSelectLineaParcial: _abrirCantidadParcial,
                          onFinalizar: () => _finalizarDespacho(orden),
                          onClearBanner: provider.clearBanner,
                          onRestoreScannerFocus: () =>
                              _scannerKey.currentState?.forceScannerFocus(),
                        ),
                      ),
      ),
    );
  }

  Widget _buildRutaPanel(OrdenSalida orden, bool isOnline) {
    final bls = orden.bls ?? const <OrdenBlTarjeta>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      orden.consecutivo,
                      style: KosmosTypography.mono(
                        fontSize: 19,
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
                ),
              ),
              Text(
                'Destino: ${orden.destinatario}',
                style: const TextStyle(
                  fontSize: 14.5,
                  color: KosmosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              BarraProgreso(
                etiqueta: 'Avance total de la orden',
                actual: orden.avance.lineasCompletas,
                total: orden.avance.lineasTotal,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...bls.map(
          (bl) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TarjetaInfo(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        size: 20,
                        color: KosmosColors.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'BL ${bl.numeroBl}',
                          style: KosmosTypography.mono(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      BadgeEstado(
                        texto: '${bl.lineasCompletas} / ${bl.lineasTotal}',
                        backgroundColor: bl.lineasCompletas == bl.lineasTotal
                            ? KosmosColors.successBg
                            : KosmosColors.infoBg,
                        textColor: bl.lineasCompletas == bl.lineasTotal
                            ? KosmosColors.success
                            : KosmosColors.infoText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  BarraProgreso(
                    etiqueta: 'Avance BL',
                    actual: bl.lineasCompletas,
                    total: bl.lineasTotal,
                  ),
                  const SizedBox(height: 10),
                  ...bl.lineas.map((l) {
                    final statusBadge = l.completa
                        ? 'COMPLETA'
                        : (l.corta ? 'CORTA' : 'PENDIENTE');
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: l.completa
                            ? KosmosColors.successBg.withValues(alpha: 0.4)
                            : (l.corta
                                ? KosmosColors.errorBg.withValues(alpha: 0.45)
                                : KosmosColors.background),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: l.completa
                              ? KosmosColors.success.withValues(alpha: 0.4)
                              : (l.corta
                                  ? KosmosColors.error.withValues(alpha: 0.4)
                                  : KosmosColors.border),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${l.bodega ?? '-'} · ${l.ubicacion ?? 'Sin ubic.'} · ${l.pallet ?? '-'}',
                                  style: KosmosTypography.mono(
                                    fontSize: 13.5,
                                    color: KosmosColors.infoText,
                                  ),
                                ),
                              ),
                              BadgeEstado.porEstado(statusBadge),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l.bulto,
                                  style: KosmosTypography.mono(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              BadgeEstado(
                                texto: l.tipo,
                                backgroundColor: Colors.white,
                                textColor: KosmosColors.textPrimary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${l.sku} · ${l.descripcion}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Confirmada: ${KosmosFormatters.cantidad(l.confirmada)} / ${KosmosFormatters.cantidad(l.solicitada)} ${l.unidad}',
                                  style: KosmosTypography.mono(fontSize: 14.5),
                                ),
                              ),
                              if (l.esParcial && orden.estaEnPicking)
                                OutlinedButton(
                                  onPressed: isOnline
                                      ? () => _abrirCantidadParcial(l)
                                      : null,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(80, 40),
                                  ),
                                  child: Text(
                                    l.corta || l.completa
                                        ? 'Corregir'
                                        : 'Ingresar',
                                  ),
                                ),
                            ],
                          ),
                          if (l.esSerial && l.seriales != null)
                            SerialesCounter(
                              seriales: l.seriales!,
                              serialesTotal: l.serialesTotal,
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
