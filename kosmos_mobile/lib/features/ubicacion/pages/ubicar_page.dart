import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/widgets/area_escaneo.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/ubicacion_models.dart';
import '../providers/ubicar_provider.dart';

/// Asistente completo de 3 pasos para Ubicación y Traslado de pallets (`CUS-008`).
class UbicarPage extends StatefulWidget {
  const UbicarPage({super.key, this.codigoInicial});

  final String? codigoInicial;

  @override
  State<UbicarPage> createState() => _UbicarPageState();
}

class _UbicarPageState extends State<UbicarPage> {
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();
  final _referenciaCtrl = TextEditingController();
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<UbicarProvider>();
      provider.reiniciar();
      if (widget.codigoInicial != null && widget.codigoInicial!.isNotEmpty) {
        provider.escanearPallet(widget.codigoInicial!);
      }
    });
  }

  @override
  void dispose() {
    _referenciaCtrl.dispose();
    super.dispose();
  }

  Future<void> _onScan(String code) async {
    final provider = context.read<UbicarProvider>();
    if (provider.step == 1) {
      await provider.escanearPallet(code);
    } else if (provider.step == 3) {
      _idempotencyKey ??= const Uuid().v4();
      final ok = await provider.confirmarEscaneoDestino(
        code,
        idempotencyKey: _idempotencyKey,
      );
      if (ok) {
        _idempotencyKey = null;
      }
    }
    _scannerKey.currentState?.forceScannerFocus();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UbicarProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline && (provider.step == 1 || provider.step == 3),
      isBusy: provider.isBusy,
      onScan: _onScan,
      child: KosmosScaffold(
        titulo: provider.esTraslado ? 'Trasladar pallet' : 'Ubicar pallet',
        subtitulo: 'Paso ${provider.step} de 3',
        isSending: provider.isBusy,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StepIndicator(currentStep: provider.step),
                  const SizedBox(height: 14),
                  if (provider.banner != null) ...[
                    FranjaResultado(
                      resultado: provider.banner,
                      onCerrar: provider.clearBanner,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (provider.step == 1)
                    _buildStep1(provider, isOnline)
                  else if (provider.step == 2)
                    _buildStep2(provider, isOnline)
                  else
                    _buildStep3(provider, isOnline),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1(UbicarProvider provider, bool isOnline) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AreaEscaneo(
          titulo: 'Paso 1 · Escanear pallet (PLT-...)',
          hint: 'PLT-DDMMAA-0000',
          enabled: isOnline,
          isSending: provider.isBusy,
          onSubmitCode: _onScan,
          onRestoreScannerFocus: () =>
              _scannerKey.currentState?.forceScannerFocus(),
        ),
        const SizedBox(height: 12),
        const TarjetaInfo(
          child: Text(
            'Escanee la etiqueta del pallet cerrado o ubicado. Si escanea un bulto por error, el sistema le indicará a qué pallet pertenece.',
            style: TextStyle(fontSize: 15, color: KosmosColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2(UbicarProvider provider, bool isOnline) {
    final pallet = provider.pallet!;
    final bodega = provider.selectedBodega;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PalletResumenCard(
          pallet: pallet,
          cliente: provider.cliente?.razonSocial,
          esTraslado: provider.esTraslado,
        ),
        const SizedBox(height: 14),
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Paso 2 · Elegir destino',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Actualizar destinos',
                    onPressed:
                        isOnline && !provider.loading ? provider.cargarDestinos : null,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (provider.loading)
                const IndicadorCarga(mensaje: 'Cargando bodegas activas...')
              else if (provider.destinos.isEmpty)
                const EstadoVacio(
                  titulo: 'No hay bodegas activas disponibles',
                  icono: Icons.warehouse_outlined,
                )
              else ...[
                DropdownButtonFormField<String>(
                  value: bodega?.codigo,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Bodega de destino',
                  ),
                  items: provider.destinos
                      .map(
                        (d) => DropdownMenuItem<String>(
                          value: d.codigo,
                          child: Text(
                            '${d.codigo} · ${d.nombre} (${d.porcentajeOcupacion}% ocup.)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (cod) {
                    final found = provider.destinos
                        .where((d) => d.codigo == cod)
                        .firstOrNull;
                    provider.seleccionarBodega(found);
                  },
                ),
                if (bodega != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: KosmosColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Ocupación actual: ${bodega.m2Ocupados} / ${bodega.tamanoM2} m² (${bodega.porcentajeOcupacion}%)',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (bodega.manejaUbicaciones) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: provider.selectedUbicacion,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Ubicación interna',
                      ),
                      items: bodega.ubicaciones
                          .map(
                            (u) => DropdownMenuItem<String>(
                              value: u,
                              child: Text(
                                u,
                                style: KosmosTypography.mono(fontSize: 15.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: provider.seleccionarUbicacion,
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _referenciaCtrl,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      labelText: 'Referencia de ubicación (opcional)',
                      hintText: 'Ej: Pasillo 2 · Rack izquierdo',
                    ),
                    onChanged: provider.setReferencia,
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: BotonGrande(
                      texto: 'Paso anterior',
                      variante: BotonVariante.secundario,
                      onPressed: provider.volverAPaso1,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BotonGrande(
                      texto: 'Continuar al escaneo',
                      onPressed: isOnline && bodega != null
                          ? () {
                              _idempotencyKey = null;
                              provider.confirmarDestinoElegido();
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep3(UbicarProvider provider, bool isOnline) {
    final pallet = provider.pallet!;
    final esperado = provider.codigoDestinoEsperado ?? '';
    final confirmado = provider.ultimoResultado != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PalletResumenCard(
          pallet: pallet,
          cliente: provider.cliente?.razonSocial,
          esTraslado: provider.esTraslado,
        ),
        const SizedBox(height: 12),
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Destino seleccionado',
                style: TextStyle(
                  fontSize: 14.5,
                  color: KosmosColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${provider.selectedBodega?.codigo} · ${provider.selectedBodega?.nombre}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KosmosColors.infoBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Código esperado a escanear:',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: KosmosColors.infoText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      esperado,
                      style: KosmosTypography.mono(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: KosmosColors.infoText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!confirmado) ...[
          AreaEscaneo(
            titulo: 'Paso 3 · Escanear etiqueta del destino',
            hint: esperado,
            enabled: isOnline,
            isSending: provider.isBusy,
            onSubmitCode: _onScan,
            onRestoreScannerFocus: () =>
                _scannerKey.currentState?.forceScannerFocus(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: BotonGrande(
                  texto: 'Cambiar destino',
                  variante: BotonVariante.secundario,
                  onPressed: provider.isBusy ? null : provider.cambiarDestino,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BotonGrande(
                  texto: 'Cancelar',
                  variante: BotonVariante.peligro,
                  onPressed: provider.isBusy
                      ? null
                      : () {
                          _referenciaCtrl.clear();
                          provider.reiniciar();
                        },
                ),
              ),
            ],
          ),
        ] else ...[
          _ResultadoConfirmadoCard(resultado: provider.ultimoResultado!),
          const SizedBox(height: 12),
          BotonGrande(
            texto: 'Ubicar otro pallet',
            icono: Icons.qr_code_scanner,
            onPressed: () {
              _referenciaCtrl.clear();
              provider.reiniciar();
            },
          ),
        ],
      ],
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    const titles = [
      '1. Escanear pallet',
      '2. Elegir destino',
      '3. Escanear destino',
    ];
    return Row(
      children: List.generate(3, (idx) {
        final stepNum = idx + 1;
        final active = stepNum == currentStep;
        final done = stepNum < currentStep;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: idx < 2 ? 8 : 0),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: active
                  ? KosmosColors.primaryBlue
                  : (done ? KosmosColors.successBg : Colors.white),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active
                    ? KosmosColors.primaryBlue
                    : (done ? KosmosColors.success : KosmosColors.border),
              ),
            ),
            child: Text(
              titles[idx],
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: active
                    ? Colors.white
                    : (done ? KosmosColors.success : KosmosColors.textSecondary),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _PalletResumenCard extends StatelessWidget {
  const _PalletResumenCard({
    required this.pallet,
    this.cliente,
    required this.esTraslado,
  });

  final dynamic pallet;
  final String? cliente;
  final bool esTraslado;

  @override
  Widget build(BuildContext context) {
    return TarjetaInfo(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pallet.codigo,
                  style: KosmosTypography.mono(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              BadgeEstado(
                texto: esTraslado ? 'TRASLADO' : 'UBICACIÓN',
                backgroundColor:
                    esTraslado ? KosmosColors.warningBg : KosmosColors.infoBg,
                textColor:
                    esTraslado ? KosmosColors.warning : KosmosColors.infoText,
              ),
              const SizedBox(width: 6),
              BadgeEstado.porEstado(pallet.estado),
            ],
          ),
          const SizedBox(height: 8),
          if (pallet.bl != null)
            Text(
              'BL: ${pallet.bl!.numeroBl}${cliente != null ? ' · $cliente' : ''}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'Bultos en pallet: ${pallet.totalBultos}',
            style: const TextStyle(
              fontSize: 14.5,
              color: KosmosColors.textSecondary,
            ),
          ),
          if (pallet.bodega != null) ...[
            const SizedBox(height: 4),
            Text(
              'Ubicación actual: ${pallet.bodega}${pallet.ubicacion != null ? ' / ${pallet.ubicacion}' : ''}',
              style: KosmosTypography.mono(
                fontSize: 14.5,
                color: KosmosColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultadoConfirmadoCard extends StatelessWidget {
  const _ResultadoConfirmadoCard({required this.resultado});

  final UbicacionResultado resultado;

  @override
  Widget build(BuildContext context) {
    return TarjetaInfo(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${resultado.operacion} confirmada',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (resultado.bodegaOrigen != null)
            Text(
              'Origen: ${resultado.bodegaOrigen!.codigo} (${resultado.bodegaOrigen!.porcentajeOcupacion}% ocup.)',
              style: const TextStyle(fontSize: 15),
            ),
          Text(
            'Destino: ${resultado.bodega.codigo} · ${resultado.bodega.nombre} (${resultado.bodega.porcentajeOcupacion}% ocup.)',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
