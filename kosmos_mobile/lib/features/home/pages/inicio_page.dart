import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/models/escaneo_resultado.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/scanner/feedback_service.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/widgets/area_escaneo.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../shared/providers/session_provider.dart';
import '../../../theme/app_theme.dart';
import '../../aforo/services/aforo_service.dart';
import '../../picking/services/picking_service.dart';
import '../../recepcion/services/recepcion_service.dart';
import '../services/escaneo_service.dart';

/// Pantalla principal del rol OPERARIO con los 5 flujos y escaneo general D14.
class InicioPage extends StatefulWidget {
  const InicioPage({super.key});

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();
  bool _scanning = false;
  bool _scanPulse = false;
  ResultadoMensaje? _scanBanner;
  EscaneoResultado? _ultimoEscaneo;

  int? _blsPendientes;
  int? _aforosEnProceso;
  int? _ordenesPicking;
  bool _loadingCounts = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargarResumenes());
  }

  Future<void> _cargarResumenes() async {
    if (!mounted) return;
    final online = context.read<ConnectivityService>().isOnline;
    if (!online) return;

    setState(() => _loadingCounts = true);
    try {
      final recepcion = context.read<RecepcionServicePort>();
      final aforo = context.read<AforoServicePort>();
      final picking = context.read<PickingServicePort>();

      final results = await Future.wait([
        recepcion.listarBls(page: 1),
        aforo.listarAforos(page: 1),
        picking.listarOrdenes(page: 1),
      ]);

      if (!mounted) return;
      setState(() {
        _blsPendientes = results[0].total;
        _aforosEnProceso = results[1].total;
        _ordenesPicking = results[2].total;
      });
    } catch (_) {
      // No inventamos contadores si falla la consulta.
    } finally {
      if (mounted) {
        setState(() => _loadingCounts = false);
      }
    }
  }

  Future<void> _identificarCodigo(String codigo) async {
    final connectivity = context.read<ConnectivityService>();
    if (!connectivity.isOnline || _scanning) return;

    final escaneoSvc = context.read<EscaneoServicePort>();
    final feedback = context.read<FeedbackPort>();

    setState(() {
      _scanning = true;
      _scanPulse = true;
    });

    try {
      final res = await escaneoSvc.identificar(codigo);
      await feedback.playSuccess();
      if (!mounted) return;
      setState(() {
        _ultimoEscaneo = res;
        _scanBanner = ResultadoMensaje.exito(
          'Código identificado: ${res.codigo} (${res.tipo.toUpperCase()})',
          detalle: _resumenDatosEscaneo(res),
        );
      });
    } on ApiException catch (e) {
      await feedback.playError();
      if (!mounted) return;
      setState(() {
        _ultimoEscaneo = null;
        _scanBanner = ResultadoMensaje.error(e.mensaje, codigo: e.codigo);
      });
    } finally {
      if (mounted) {
        setState(() {
          _scanning = false;
          _scanPulse = false;
        });
        _scannerKey.currentState?.forceScannerFocus();
      }
    }
  }

  String _resumenDatosEscaneo(EscaneoResultado res) {
    final d = res.datos;
    if (res.isPallet) {
      final bl = d['bl'] is Map ? d['bl']['numero_bl'] : null;
      final ubic = d['ubicacion'] != null ? ' · ${d['ubicacion']}' : '';
      return 'Estado: ${d['estado']} · Bultos: ${d['bultos'] ?? 0}'
          '${bl != null ? ' · BL $bl' : ''}'
          '${d['bodega'] != null ? ' · Bodega ${d['bodega']}$ubic' : ''}';
    }
    if (res.isBulto) {
      final bl = d['bl'] is Map ? d['bl']['numero_bl'] : null;
      return 'Estado: ${d['estado']} · Pallet: ${d['pallet'] ?? 'Sin pallet'}'
          '${bl != null ? ' · BL $bl' : ''}';
    }
    if (res.isSerial) {
      return 'SKU: ${d['sku']} · Estado: ${d['estado']} (${d['estado_legal']}) · Bulto: ${d['bulto']}';
    }
    if (res.isUbicacion) {
      return 'Estado: ${d['estado']} · Ubicación: ${d['codigo_ubicacion']}';
    }
    if (res.isBodega) {
      return '${d['nombre']} · Ocupación: ${d['porcentaje_ocupacion'] ?? 0}%';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final user = session.usuario;

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline,
      isBusy: _scanning,
      onScanReceivedFeedback: () {
        if (mounted) setState(() => _scanPulse = true);
      },
      onScan: _identificarCodigo,
      child: KosmosScaffold(
        titulo: 'KOSMOS WMS',
        subtitulo: user != null ? 'Operario: ${user.nombre}' : 'Operario',
        showBack: false,
        showLogout: true,
        isSending: _scanning,
        extraActions: [
          IconButton(
            tooltip: 'Actualizar contadores',
            onPressed: _loadingCounts ? null : _cargarResumenes,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Cambiar contraseña',
            onPressed: () => context.push('/cambiar-clave'),
            icon: const Icon(Icons.password_outlined),
          ),
        ],
        body: RefreshIndicator(
          onRefresh: _cargarResumenes,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final crossAxisCount = width >= 960
                  ? 3
                  : (width >= 600 ? 2 : 1);

              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (session.noticeMessage != null) ...[
                      FranjaResultado(
                        resultado: ResultadoMensaje.advertencia(
                          session.noticeMessage!,
                        ),
                        onCerrar: session.clearMessages,
                      ),
                      const SizedBox(height: 12),
                    ],
                    // 5 accesos principales
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: crossAxisCount == 1 ? 3.2 : 2.0,
                      children: [
                        _AccesoModuloCard(
                          titulo: '1. Recepción',
                          descripcion: 'BLs, bultos, pallets y cierre',
                          icono: Icons.move_to_inbox_outlined,
                          color: KosmosColors.primaryBlue,
                          contadorTexto: _blsPendientes != null
                              ? '$_blsPendientes disponibles'
                              : null,
                          onTap: () => context.push('/recepcion'),
                        ),
                        _AccesoModuloCard(
                          titulo: '2. Ubicar o trasladar',
                          descripcion: 'Asistente de 3 pasos por pallet',
                          icono: Icons.forklift,
                          color: const Color(0xFF0F766E),
                          onTap: () => context.push('/ubicar'),
                        ),
                        _AccesoModuloCard(
                          titulo: '3. Aforo',
                          descripcion: 'Conteo por línea y seriales',
                          icono: Icons.fact_check_outlined,
                          color: const Color(0xFFB45309),
                          contadorTexto: _aforosEnProceso != null
                              ? '$_aforosEnProceso en proceso'
                              : null,
                          onTap: () => context.push('/aforos'),
                        ),
                        _AccesoModuloCard(
                          titulo: '4. Picking y despacho',
                          descripcion: 'Ruta por BL, escaneo y nota PDF',
                          icono: Icons.local_shipping_outlined,
                          color: KosmosColors.success,
                          contadorTexto: _ordenesPicking != null
                              ? '$_ordenesPicking órdenes'
                              : null,
                          onTap: () => context.push('/picking'),
                        ),
                        _AccesoModuloCard(
                          titulo: '5. Reimprimir etiqueta',
                          descripcion: 'Etiquetas ZPL de bulto o pallet',
                          icono: Icons.print_outlined,
                          color: KosmosColors.headerDark,
                          onTap: () => context.push('/etiquetas/reimprimir'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AreaEscaneo(
                      titulo: 'Escaneo general de etiqueta',
                      hint: 'Escanee PLT-..., BUL-..., serial, bodega o ubicación',
                      enabled: isOnline,
                      isSending: _scanning,
                      lastScanFeedback: _scanPulse,
                      onSubmitCode: _identificarCodigo,
                      onRestoreScannerFocus: () =>
                          _scannerKey.currentState?.forceScannerFocus(),
                    ),
                    if (_scanBanner != null) ...[
                      const SizedBox(height: 10),
                      FranjaResultado(
                        resultado: _scanBanner,
                        onCerrar: () => setState(() => _scanBanner = null),
                        accionTexto: _ultimoEscaneo != null &&
                                (_ultimoEscaneo!.isPallet ||
                                    _ultimoEscaneo!.isBulto)
                            ? (_ultimoEscaneo!.isPallet
                                ? 'Ir a Ubicar'
                                : 'Reimprimir')
                            : null,
                        onAccion: _ultimoEscaneo != null &&
                                (_ultimoEscaneo!.isPallet ||
                                    _ultimoEscaneo!.isBulto)
                            ? () {
                                final item = _ultimoEscaneo!;
                                if (item.isPallet) {
                                  context.push(
                                    '/ubicar?codigo=${Uri.encodeComponent(item.codigo)}',
                                  );
                                } else {
                                  context.push(
                                    '/etiquetas/reimprimir?codigo=${Uri.encodeComponent(item.codigo)}',
                                  );
                                }
                              }
                            : null,
                      ),
                    ],
                    const SizedBox(height: 16),
                    TarjetaInfo(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Row(
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                size: 20,
                                color: KosmosColors.headerDark,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Reglas operativas del turno',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: KosmosColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8),
                          Text(
                            '• Toda confirmación depende de la respuesta del servidor; sin conexión no se registran operaciones.\n'
                            '• Al finalizar una recepción la mercancía queda en cuarentena y no se reabre.\n'
                            '• Los cierres parciales de picking, activación/cierre de aforos y legalizaciones son gestionados por el Supervisor en la web.',
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.4,
                              color: KosmosColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AccesoModuloCard extends StatelessWidget {
  const _AccesoModuloCard({
    required this.titulo,
    required this.descripcion,
    required this.icono,
    required this.color,
    required this.onTap,
    this.contadorTexto,
  });

  final String titulo;
  final String descripcion;
  final IconData icono;
  final Color color;
  final VoidCallback onTap;
  final String? contadorTexto;

  @override
  Widget build(BuildContext context) {
    return TarjetaInfo(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icono, color: color, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: KosmosColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  descripcion,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: KosmosColors.textSecondary,
                  ),
                ),
                if (contadorTexto != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    contadorTexto!,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right,
            color: KosmosColors.textSecondary,
          ),
        ],
      ),
    );
  }
}
