import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/area_escaneo.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/barra_progreso.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/impresion_resultado_dialog.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/panel_responsive.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../theme/app_theme.dart';
import '../models/recepcion_models.dart';
import '../providers/pallet_provider.dart';
import '../providers/recepcion_provider.dart';
import '../widgets/bulto_detalle_sheet.dart';
import 'registrar_bulto_page.dart';

/// Pantalla operativa de recepción del BL (referencia visual: tablet dos paneles maqueta A / teléfono).
class RecepcionBlPage extends StatefulWidget {
  const RecepcionBlPage({super.key, required this.blId});

  final int blId;

  @override
  State<RecepcionBlPage> createState() => _RecepcionBlPageState();
}

class _RecepcionBlPageState extends State<RecepcionBlPage> {
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<RecepcionProvider>()
          .cargarRecepcion(widget.blId, resetSesion: true);
    });
  }

  Future<void> _onScanCode(String code) async {
    final cleaned = code.trim().toUpperCase();
    if (cleaned.startsWith('PLT-')) {
      await _abrirPalletPorCodigo(cleaned);
      return;
    }
    final provider = context.read<RecepcionProvider>();
    final bulto = await provider.consultarBulto(cleaned);
    if (bulto != null && mounted) {
      await BultoDetalleSheet.mostrar(
        context,
        bulto: bulto,
        blEnRecepcion: provider.recepcion?.estaEnRecepcion ?? false,
      );
      _scannerKey.currentState?.forceScannerFocus();
    }
  }

  Future<void> _crearPallet() async {
    final palletProvider = context.read<PalletProvider>();
    final printer = context.read<ZplPrinterPort>();
    final outcome = await palletProvider.crearPallet(widget.blId);
    if (outcome == null || !mounted) return;

    await ImpresionResultadoDialog.mostrar(
      context,
      titulo: 'Pallet creado',
      mensajeGuardado: 'Se creó el pallet ${outcome.pallet.codigo}.',
      etiquetas: [outcome.etiqueta],
      initialPrintResult: outcome.printResult,
      printer: printer,
    );

    if (!mounted) return;
    await context.push(
      '/recepcion/${widget.blId}/pallet?codigo=${Uri.encodeComponent(outcome.pallet.codigo)}',
    );
    if (mounted) {
      context.read<RecepcionProvider>().cargarRecepcion(widget.blId);
      _scannerKey.currentState?.forceScannerFocus();
    }
  }

  Future<void> _abrirPalletPorCodigo(String codigo) async {
    await context.push(
      '/recepcion/${widget.blId}/pallet?codigo=${Uri.encodeComponent(codigo)}',
    );
    if (mounted) {
      context.read<RecepcionProvider>().cargarRecepcion(widget.blId);
      _scannerKey.currentState?.forceScannerFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecepcionProvider>();
    final palletProvider = context.watch<PalletProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final rec = provider.recepcion;
    final isTwoPane = ResponsiveBreakpoints.isTwoPane(context);

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline,
      isBusy: provider.isBusy,
      onScan: _onScanCode,
      child: KosmosScaffold(
        titulo: rec != null ? 'BL ${rec.numeroBl}' : 'Recepción de BL',
        subtitulo: rec?.cliente != null
            ? '${rec!.cliente!.codigo} · ${rec.cliente!.razonSocial}'
            : null,
        isSending: provider.isBusy || palletProvider.isBusy,
        extraActions: [
          IconButton(
            tooltip: 'Actualizar resumen del servidor',
            onPressed: isOnline && !provider.loadingDetalle
                ? () => provider.cargarRecepcion(widget.blId)
                : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
        body: provider.loadingDetalle && rec == null
            ? const IndicadorCarga(mensaje: 'Cargando resumen del BL...')
            : rec == null
                ? EstadoVacio(
                    titulo: 'No se pudo cargar el BL',
                    subtitulo: provider.banner?.mensaje,
                    accionTexto: 'Reintentar',
                    onAccion: () => provider.cargarRecepcion(widget.blId),
                  )
                : PanelResponsive(
                    leftFlex: 6,
                    rightFlex: 5,
                    leftPanel: _buildLeftPanel(
                      context,
                      rec,
                      provider,
                      palletProvider,
                      isOnline,
                      isTwoPane,
                    ),
                    rightPanel: _buildRightPanel(
                      context,
                      rec,
                      provider,
                      palletProvider,
                      isOnline,
                      isTwoPane,
                    ),
                  ),
      ),
    );
  }

  Widget _buildLeftPanel(
    BuildContext context,
    BlRecepcion rec,
    RecepcionProvider provider,
    PalletProvider palletProvider,
    bool isOnline,
    bool isTwoPane,
  ) {
    final activePallet = palletProvider.palletsEnSesion
        .where((p) => p.bl?.id == rec.blId)
        .toList();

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
                      rec.numeroBl,
                      style: KosmosTypography.mono(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BadgeEstado.porEstado(rec.estado),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Contadores oficiales del servidor (actualice si trabajan varios operarios en simultáneo).',
                style: TextStyle(
                  fontSize: 13.5,
                  color: KosmosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              BarraProgreso(
                etiqueta: 'Bultos recibidos',
                actual: rec.bultos.recibidos,
                total: rec.bultos.esperados,
                valorTexto:
                    '${rec.bultos.recibidos} / ${rec.bultos.esperados} (sin pallet: ${rec.bultos.sinPallet})',
              ),
              const SizedBox(height: 10),
              BarraProgreso(
                etiqueta: 'Unidades totales',
                actual: KosmosFormatters.parseDouble(rec.unidades.recibidas),
                total: KosmosFormatters.parseDouble(rec.unidades.esperadas),
                valorTexto:
                    '${KosmosFormatters.cantidad(rec.unidades.recibidas)} / ${KosmosFormatters.cantidad(rec.unidades.esperadas)}',
              ),
              const SizedBox(height: 10),
              BarraProgreso(
                etiqueta:
                    'Peso bruto (±${rec.pesoKg.toleranciaPct}% tolerancia)',
                actual: KosmosFormatters.parseDouble(rec.pesoKg.recibido),
                total: KosmosFormatters.parseDouble(rec.pesoKg.esperado),
                color: rec.pesoKg.dentroDeTolerancia
                    ? KosmosColors.success
                    : KosmosColors.warning,
                valorTexto:
                    '${KosmosFormatters.cantidad(rec.pesoKg.recibido)} / ${KosmosFormatters.cantidad(rec.pesoKg.esperado)} kg',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  BadgeEstado(
                    texto: 'Pallets abiertos: ${rec.pallets.abiertos}',
                    backgroundColor: KosmosColors.warningBg,
                    textColor: KosmosColors.warning,
                  ),
                  BadgeEstado(
                    texto: 'Cerrados: ${rec.pallets.cerrados}',
                    backgroundColor: KosmosColors.infoBg,
                    textColor: KosmosColors.infoText,
                  ),
                  BadgeEstado(
                    texto: 'Ubicados: ${rec.pallets.ubicados}',
                    backgroundColor: KosmosColors.successBg,
                    textColor: KosmosColors.success,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Manifiesto de productos',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...rec.productos.map(
                (p) => Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: KosmosColors.border),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.sku,
                              style: KosmosTypography.mono(fontSize: 15),
                            ),
                            Text(
                              p.descripcion,
                              style: const TextStyle(
                                fontSize: 14.5,
                                color: KosmosColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${KosmosFormatters.cantidad(p.recibidas)} / ${KosmosFormatters.cantidad(p.esperadas)} ${p.unidad}',
                            style: KosmosTypography.mono(fontSize: 15),
                          ),
                          Text(
                            'Dif: ${KosmosFormatters.cantidad(p.diferencia)}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: KosmosFormatters.parseDouble(p.diferencia) ==
                                      0
                                  ? KosmosColors.success
                                  : KosmosColors.warning,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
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
              const Text(
                'Bultos y pallets consultados en sesión',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Escanee o consulte un código BUL-... o PLT-... para ver detalles, anular bultos o armar pallets.',
                style: TextStyle(
                  fontSize: 14,
                  color: KosmosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              AreaEscaneo(
                titulo: 'Consultar bulto o pallet',
                hint: 'BUL-DDMMAA-0000 o PLT-DDMMAA-0000',
                enabled: isOnline,
                isSending: provider.isBusy,
                onSubmitCode: _onScanCode,
                onRestoreScannerFocus: () =>
                    _scannerKey.currentState?.forceScannerFocus(),
              ),
              if (activePallet.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Pallets recientes:',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: activePallet
                      .map(
                        (p) => ActionChip(
                          label: Text(
                            '${p.codigo} (${p.estado} · ${p.totalBultos})',
                            style: KosmosTypography.mono(fontSize: 13.5),
                          ),
                          onPressed: () => _abrirPalletPorCodigo(p.codigo),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (provider.bultosEnSesion.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Bultos recientes:',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                ...provider.bultosEnSesion.map(
                  (b) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      b.codigo,
                      style: KosmosTypography.mono(fontSize: 15.5),
                    ),
                    subtitle: Text(
                      'Peso: ${KosmosFormatters.cantidad(b.pesoBrutoKg, unidad: 'kg')} · Pallet: ${b.pallet ?? 'Sin pallet'}',
                    ),
                    trailing: BadgeEstado.porEstado(b.estado),
                    onTap: () => BultoDetalleSheet.mostrar(
                      context,
                      bulto: b,
                      blEnRecepcion: rec.estaEnRecepcion,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRightPanel(
    BuildContext context,
    BlRecepcion rec,
    RecepcionProvider provider,
    PalletProvider palletProvider,
    bool isOnline,
    bool isTwoPane,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (provider.banner != null) ...[
          FranjaResultado(
            resultado: provider.banner,
            onCerrar: provider.clearBanner,
          ),
          const SizedBox(height: 12),
        ],
        if (rec.estaProgramado)
          TarjetaInfo(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'BL pendiente de inicio',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: KosmosColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Inicie la recepción para habilitar el registro de bultos y armado de pallets.',
                  style: TextStyle(
                    fontSize: 15,
                    color: KosmosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                BotonGrande(
                  texto: 'Iniciar recepción',
                  icono: Icons.play_arrow,
                  loading: provider.isBusy,
                  onPressed: isOnline
                      ? () => provider.iniciarRecepcion(rec.blId)
                      : null,
                ),
              ],
            ),
          )
        else if (rec.estaEnRecepcion) ...[
          if (isTwoPane) ...[
            RegistrarBultoForm(recepcion: rec),
            const SizedBox(height: 14),
          ] else ...[
            BotonGrande(
              texto: 'Nuevo bulto',
              icono: Icons.add_box_outlined,
              onPressed: isOnline
                  ? () async {
                      await context.push('/recepcion/${rec.blId}/nuevo-bulto');
                      if (context.mounted) {
                        provider.cargarRecepcion(rec.blId);
                      }
                    }
                  : null,
            ),
            const SizedBox(height: 10),
          ],
          TarjetaInfo(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Acciones de pallet y cierre',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: KosmosColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                BotonGrande(
                  texto: 'Nuevo pallet',
                  icono: Icons.view_module_outlined,
                  variante: BotonVariante.secundario,
                  loading: palletProvider.isBusy,
                  onPressed: isOnline ? _crearPallet : null,
                ),
                const SizedBox(height: 10),
                BotonGrande(
                  texto: 'Armar o consultar pallet',
                  icono: Icons.qr_code_2,
                  variante: BotonVariante.secundario,
                  onPressed: isOnline
                      ? () => context.push('/recepcion/${rec.blId}/pallet')
                      : null,
                ),
                const SizedBox(height: 10),
                BotonGrande(
                  texto: 'Reimprimir etiqueta',
                  icono: Icons.print_outlined,
                  variante: BotonVariante.secundario,
                  onPressed: isOnline
                      ? () => context.push('/etiquetas/reimprimir')
                      : null,
                ),
                const SizedBox(height: 12),
                BotonGrande(
                  texto: 'Finalizar recepción',
                  icono: Icons.check_circle_outline,
                  variante: BotonVariante.exito,
                  onPressed: isOnline
                      ? () async {
                          await context.push('/recepcion/${rec.blId}/finalizar');
                          if (context.mounted) {
                            provider.cargarRecepcion(rec.blId);
                          }
                        }
                      : null,
                ),
              ],
            ),
          ),
        ] else
          TarjetaInfo(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FranjaResultado(
                  resultado: ResultadoMensaje.exito(
                    'Recepción finalizada (${rec.estado}). Este BL no admite más bultos ni cambios.',
                  ),
                ),
                const SizedBox(height: 12),
                BotonGrande(
                  texto: 'Volver a lista de BLs',
                  variante: BotonVariante.secundario,
                  onPressed: () => context.pop(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
