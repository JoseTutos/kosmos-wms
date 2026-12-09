import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/area_escaneo.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/barra_progreso.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/dialogo_confirmar.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/panel_responsive.dart';
import '../../../core/widgets/selector_numerico.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/aforo_models.dart';
import '../providers/aforo_provider.dart';
import '../widgets/serializar_linea_sheet.dart';

/// Conteo de mercancía y generación de seriales en aforo (`CUS-009`).
/// Referencia visual: Aforo · contar · tablet.
class ContarBultoPage extends StatefulWidget {
  const ContarBultoPage({super.key, required this.aforoId});

  final int aforoId;

  @override
  State<ContarBultoPage> createState() => _ContarBultoPageState();
}

class _ContarBultoPageState extends State<ContarBultoPage> {
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();
  final _cantidadCtrl = TextEditingController();
  int? _syncedDetalleId;
  String? _conteoKey;
  String? _serialKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<AforoProvider>()
          .cargarAforo(widget.aforoId, resetSelection: true);
    });
  }

  @override
  void dispose() {
    _cantidadCtrl.dispose();
    super.dispose();
  }

  void _syncInputWithSelected(AforoDetalleModel? detalle) {
    if (detalle == null) return;
    if (_syncedDetalleId != detalle.id) {
      _syncedDetalleId = detalle.id;
      _conteoKey = null;
      _serialKey = null;
      final source = detalle.cantidadContada ?? detalle.cantidadManifiesto;
      _cantidadCtrl.text = KosmosFormatters.cantidad(source).replaceAll(',', '.');
    }
  }

  Future<void> _guardarConteo(AforoModel aforo, AforoDetalleModel detalle) async {
    final apiCantidad = KosmosFormatters.toApiDecimal(_cantidadCtrl.text);
    final parsed = double.tryParse(apiCantidad);
    if (parsed == null || parsed < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingrese una cantidad válida mayor o igual a 0.'),
          backgroundColor: KosmosColors.error,
        ),
      );
      return;
    }
    if (detalle.esEntero && parsed != parsed.roundToDouble()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${detalle.sku} se maneja en unidades (UND): ingrese un número entero.',
          ),
          backgroundColor: KosmosColors.error,
        ),
      );
      return;
    }

    if (detalle.seriales > 0) {
      final confirm = await DialogoConfirmar.mostrar(
        context,
        titulo: 'Corregir conteo con seriales',
        mensaje:
            'Si cambia la cantidad contada, los ${detalle.seriales} seriales generados previamente para esta línea se descartarán y deberá generarlos nuevamente.',
        confirmarTexto: 'Guardar conteo',
      );
      if (!confirm || !mounted) return;
    }

    _conteoKey ??= const Uuid().v4();
    final ok = await context.read<AforoProvider>().registrarConteo(
          aforoId: aforo.id,
          detalleId: detalle.id,
          cantidad: apiCantidad,
          idempotencyKey: _conteoKey,
        );
    if (ok) {
      _conteoKey = null;
    }
    _scannerKey.currentState?.forceScannerFocus();
  }

  Future<void> _generarSeriales(
    AforoModel aforo,
    AforoDetalleModel detalle,
  ) async {
    if (detalle.seriales > 0) {
      final confirm = await DialogoConfirmar.mostrar(
        context,
        titulo: 'Regenerar seriales',
        mensaje:
            'Ya existen ${detalle.seriales} seriales para esta línea. Al regenerarlos se reemplazarán los anteriores.',
        confirmarTexto: 'Regenerar e imprimir',
      );
      if (!confirm || !mounted) return;
    }

    _serialKey ??= const Uuid().v4();
    final provider = context.read<AforoProvider>();
    final printer = context.read<ZplPrinterPort>();
    final outcome = await provider.generarSeriales(
      aforoId: aforo.id,
      detalleId: detalle.id,
      idempotencyKey: _serialKey,
    );

    if (outcome != null && mounted) {
      _serialKey = null;
      await SerializarLineaSheet.mostrar(
        context,
        resultado: outcome.resultado,
        initialPrintResult: outcome.printResult,
        printer: printer,
      );
      _scannerKey.currentState?.forceScannerFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AforoProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final aforo = provider.aforo;
    final selected = provider.selectedDetalle;
    _syncInputWithSelected(selected);

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline && aforo != null,
      isBusy: provider.isBusy,
      onScan: (code) => provider.filtrarPorBultoEscaneado(code),
      child: KosmosScaffold(
        titulo: aforo != null ? 'Aforo ${aforo.codigo}' : 'Conteo de aforo',
        subtitulo: aforo?.bl != null
            ? 'BL ${aforo!.bl!.numeroBl}${aforo.bl!.cliente != null ? ' · ${aforo.bl!.cliente}' : ''}'
            : null,
        isSending: provider.isBusy,
        extraActions: [
          IconButton(
            tooltip: 'Actualizar desde servidor',
            onPressed: isOnline && !provider.loadingDetalle
                ? () => provider.cargarAforo(widget.aforoId)
                : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
        body: provider.loadingDetalle && aforo == null
            ? const IndicadorCarga(mensaje: 'Cargando líneas del aforo...')
            : aforo == null
                ? EstadoVacio(
                    titulo: 'No se pudo cargar el aforo',
                    subtitulo: provider.banner?.mensaje,
                    accionTexto: 'Reintentar',
                    onAccion: () => provider.cargarAforo(widget.aforoId),
                  )
                : PanelResponsive(
                    leftFlex: 5,
                    rightFlex: 5,
                    leftPanel: _buildLeftPanel(provider, aforo, selected, isOnline),
                    rightPanel:
                        _buildRightPanel(provider, aforo, selected, isOnline),
                  ),
      ),
    );
  }

  Widget _buildLeftPanel(
    AforoProvider provider,
    AforoModel aforo,
    AforoDetalleModel? selected,
    bool isOnline,
  ) {
    final detalles = provider.filteredDetalles;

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
                      aforo.codigo,
                      style: KosmosTypography.mono(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BadgeEstado.porEstado(aforo.estado),
                ],
              ),
              const SizedBox(height: 10),
              BarraProgreso(
                etiqueta: 'Avance del conteo',
                actual: aforo.lineasContadas,
                total: aforo.lineasTotal,
              ),
              const SizedBox(height: 12),
              AreaEscaneo(
                titulo: 'Ubicar bulto por escaneo (BUL-...)',
                hint: 'Escanee BUL-... para filtrar sus líneas',
                enabled: isOnline,
                isSending: provider.isBusy,
                onSubmitCode: provider.filtrarPorBultoEscaneado,
                onRestoreScannerFocus: () =>
                    _scannerKey.currentState?.forceScannerFocus(),
              ),
              if (provider.bultoFilter != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Chip(
                      label: Text(
                        'Filtro: ${provider.bultoFilter}',
                        style: KosmosTypography.mono(fontSize: 13.5),
                      ),
                      onDeleted: provider.clearBultoFilter,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...detalles.map((d) {
          final isSelected = selected?.id == d.id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TarjetaInfo(
              borderColor:
                  isSelected ? KosmosColors.primaryBlue : null,
              backgroundColor:
                  isSelected ? KosmosColors.infoBg : Colors.white,
              onTap: () => provider.selectDetalle(d.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${d.bulto} · ${d.sku}',
                          style: KosmosTypography.mono(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      BadgeEstado(
                        texto: d.estaContada ? 'CONTADA' : 'PENDIENTE',
                        backgroundColor: d.estaContada
                            ? KosmosColors.successBg
                            : KosmosColors.warningBg,
                        textColor: d.estaContada
                            ? KosmosColors.success
                            : KosmosColors.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    d.descripcion,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: KosmosColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pallet: ${d.pallet ?? '-'} · Bodega: ${d.bodega ?? '-'}',
                    style: KosmosTypography.mono(
                      fontSize: 13.5,
                      color: KosmosColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Recibida: ${KosmosFormatters.cantidad(d.cantidadManifiesto, unidad: d.unidadMedida)}',
                        style: const TextStyle(fontSize: 14.5),
                      ),
                      Text(
                        'Contada: ${d.cantidadContada != null ? KosmosFormatters.cantidad(d.cantidadContada, unidad: d.unidadMedida) : '-'}',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (d.diferencia != null)
                        Text(
                          'Dif: ${KosmosFormatters.cantidad(d.diferencia)}',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: KosmosFormatters.parseDouble(d.diferencia) == 0
                                ? KosmosColors.success
                                : KosmosColors.warning,
                          ),
                        ),
                      if (d.serializable)
                        Text(
                          'Seriales: ${d.seriales}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: KosmosColors.infoText,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildRightPanel(
    AforoProvider provider,
    AforoModel aforo,
    AforoDetalleModel? detalle,
    bool isOnline,
  ) {
    if (detalle == null) {
      return const TarjetaInfo(
        child: EstadoVacio(
          titulo: 'Seleccione una línea para contar',
          icono: Icons.touch_app_outlined,
        ),
      );
    }

    final preliminarNum =
        double.tryParse(_cantidadCtrl.text.trim().replaceAll(',', '.'));
    final manifiestoNum =
        KosmosFormatters.parseDouble(detalle.cantidadManifiesto);
    final difPreliminar =
        preliminarNum != null ? (preliminarNum - manifiestoNum) : null;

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
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      detalle.bulto,
                      style: KosmosTypography.mono(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BadgeEstado(
                    texto: 'Línea #${detalle.id}',
                    backgroundColor: KosmosColors.background,
                    textColor: KosmosColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${detalle.sku} · ${detalle.descripcion}',
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Unidad: ${detalle.unidadMedida} · Cantidad recibida (sistema): ${KosmosFormatters.cantidad(detalle.cantidadManifiesto, unidad: detalle.unidadMedida)}',
                style: const TextStyle(
                  fontSize: 15,
                  color: KosmosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              SelectorNumerico(
                controller: _cantidadCtrl,
                label: 'Cantidad real contada',
                entero: detalle.esEntero,
                min: 0,
                step: 1,
                unidad: detalle.unidadMedida,
                enabled: !provider.isBusy && aforo.estaEnProceso,
                errorText: provider.fieldErrors['cantidad']?.firstOrNull,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              if (difPreliminar != null)
                Text(
                  'Diferencia preliminar visual: ${KosmosFormatters.cantidad(difPreliminar)} ${detalle.unidadMedida} (el valor oficial lo confirma el servidor)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: KosmosColors.textSecondary,
                  ),
                ),
              const SizedBox(height: 14),
              BotonGrande(
                texto: detalle.estaContada
                    ? 'Actualizar conteo'
                    : 'Guardar conteo',
                icono: Icons.save_outlined,
                loading: provider.isBusy,
                onPressed: isOnline && aforo.estaEnProceso
                    ? () => _guardarConteo(aforo, detalle)
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Serialización',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              if (!detalle.serializable)
                const Text(
                  'Este producto no es UND: solo se serializan productos manejados en unidades enteras (UND).',
                  style: TextStyle(
                    fontSize: 14.5,
                    color: KosmosColors.textSecondary,
                  ),
                )
              else ...[
                Text(
                  'Seriales registrados en la línea: ${detalle.seriales}',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'La numeración se asigna en el servidor. Si corrige el conteo, los seriales se descartan y debe regenerarlos.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: KosmosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                BotonGrande(
                  texto: detalle.seriales > 0
                      ? 'Regenerar e imprimir seriales'
                      : 'Generar e imprimir seriales',
                  icono: Icons.qr_code_2,
                  variante: BotonVariante.secundario,
                  loading: provider.isBusy,
                  onPressed: isOnline &&
                          aforo.estaEnProceso &&
                          detalle.estaContada
                      ? () => _generarSeriales(aforo, detalle)
                      : null,
                ),
                if (!detalle.estaContada)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Guarde primero el conteo de la línea para habilitar la serialización.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: KosmosColors.warning,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        FranjaResultado(
          resultado: ResultadoMensaje.info(
            'El cierre o cancelación del aforo es realizado únicamente por el Supervisor desde la web.',
          ),
        ),
      ],
    );
  }
}
