import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/widgets/area_escaneo.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/dialogo_confirmar.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/impresion_resultado_dialog.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/panel_responsive.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/recepcion_models.dart';
import '../providers/pallet_provider.dart';

/// Armado y consulta de pallet (`CUS-006`): crear, escanear bultos, retirar, cerrar, reabrir, eliminar vacío.
class ArmarPalletPage extends StatefulWidget {
  const ArmarPalletPage({
    super.key,
    required this.blId,
    this.codigoInicial,
  });

  final int blId;
  final String? codigoInicial;

  @override
  State<ArmarPalletPage> createState() => _ArmarPalletPageState();
}

class _ArmarPalletPageState extends State<ArmarPalletPage> {
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.codigoInicial != null && widget.codigoInicial!.isNotEmpty) {
        context.read<PalletProvider>().cargarPallet(widget.codigoInicial!);
      }
    });
  }

  Future<void> _crearNuevoPallet() async {
    final provider = context.read<PalletProvider>();
    final printer = context.read<ZplPrinterPort>();
    final outcome = await provider.crearPallet(widget.blId);
    if (outcome != null && mounted) {
      await ImpresionResultadoDialog.mostrar(
        context,
        titulo: 'Pallet creado',
        mensajeGuardado: 'Pallet ${outcome.pallet.codigo} creado.',
        etiquetas: [outcome.etiqueta],
        initialPrintResult: outcome.printResult,
        printer: printer,
      );
      _scannerKey.currentState?.forceScannerFocus();
    }
  }

  Future<void> _procesarEscaneo(String codigo) async {
    final clean = codigo.trim().toUpperCase();
    final provider = context.read<PalletProvider>();
    if (clean.startsWith('PLT-')) {
      await provider.cargarPallet(clean);
    } else if (provider.pallet != null) {
      await provider.agregarBulto(clean);
    } else {
      await provider.cargarPallet(clean);
    }
    _scannerKey.currentState?.forceScannerFocus();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PalletProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final pallet = provider.pallet;

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline,
      isBusy: provider.isBusy || provider.loading,
      onScan: _procesarEscaneo,
      child: KosmosScaffold(
        titulo: pallet != null ? 'Pallet ${pallet.codigo}' : 'Armar pallet',
        subtitulo: pallet?.bl != null ? 'BL ${pallet!.bl!.numeroBl}' : null,
        isSending: provider.isBusy,
        extraActions: [
          if (pallet != null)
            IconButton(
              tooltip: 'Actualizar pallet',
              onPressed: isOnline && !provider.loading
                  ? () => provider.cargarPallet(pallet.codigo)
                  : null,
              icon: const Icon(Icons.refresh),
            ),
        ],
        body: provider.loading
            ? const IndicadorCarga(mensaje: 'Cargando pallet...')
            : PanelResponsive(
                leftFlex: 5,
                rightFlex: 5,
                leftPanel: _buildPalletPanel(context, provider, pallet, isOnline),
                rightPanel: _buildActionsPanel(context, provider, pallet, isOnline),
              ),
      ),
    );
  }

  Widget _buildPalletPanel(
    BuildContext context,
    PalletProvider provider,
    PalletModel? pallet,
    bool isOnline,
  ) {
    if (pallet == null) {
      return TarjetaInfo(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const EstadoVacio(
              titulo: 'Ningún pallet seleccionado',
              subtitulo:
                  'Cree un pallet nuevo o escanee un código PLT-... existente para asociar bultos.',
              icono: Icons.view_module_outlined,
            ),
            if (provider.palletsEnSesion.isNotEmpty) ...[
              const Divider(height: 24),
              const Text(
                'Pallets consultados en esta sesión:',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: provider.palletsEnSesion
                    .map(
                      (p) => ActionChip(
                        label: Text(
                          '${p.codigo} (${p.estado} · ${p.totalBultos})',
                          style: KosmosTypography.mono(fontSize: 13.5),
                        ),
                        onPressed: isOnline
                            ? () => provider.cargarPallet(p.codigo)
                            : null,
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      );
    }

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
                      pallet.codigo,
                      style: KosmosTypography.mono(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BadgeEstado.porEstado(pallet.estado),
                ],
              ),
              const SizedBox(height: 8),
              if (pallet.bl != null)
                Text(
                  'BL asociado: ${pallet.bl!.numeroBl}',
                  style: KosmosTypography.mono(
                    fontSize: 15,
                    color: KosmosColors.textSecondary,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                'Cantidad de bultos: ${pallet.totalBultos}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
              if (pallet.bodega != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Ubicación actual: ${pallet.bodega}${pallet.ubicacion != null ? ' / ${pallet.ubicacion}' : ''}',
                  style: KosmosTypography.mono(
                    fontSize: 14.5,
                    color: KosmosColors.success,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bultos asociados (${pallet.bultos.length})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (pallet.bultos.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'Pallet vacío. Escanee bultos BUL-... para asociarlos.',
                      style: TextStyle(
                        fontSize: 15,
                        color: KosmosColors.textSecondary,
                      ),
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: pallet.bultos.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final codigoBulto = pallet.bultos[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.inventory_2_outlined,
                        color: KosmosColors.primaryBlue,
                      ),
                      title: Text(
                        codigoBulto,
                        style: KosmosTypography.mono(fontSize: 16),
                      ),
                      trailing: pallet.estaAbierto
                          ? IconButton(
                              tooltip: 'Retirar bulto del pallet',
                              onPressed: isOnline && !provider.isBusy
                                  ? () async {
                                      final ok = await DialogoConfirmar.mostrar(
                                        context,
                                        titulo: 'Retirar bulto',
                                        mensaje:
                                            '¿Retirar el bulto $codigoBulto del pallet ${pallet.codigo}?',
                                        confirmarTexto: 'Retirar',
                                      );
                                      if (ok && context.mounted) {
                                        await provider.retirarBulto(codigoBulto);
                                        _scannerKey.currentState
                                            ?.forceScannerFocus();
                                      }
                                    }
                                  : null,
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                color: KosmosColors.error,
                              ),
                            )
                          : null,
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionsPanel(
    BuildContext context,
    PalletProvider provider,
    PalletModel? pallet,
    bool isOnline,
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
        AreaEscaneo(
          titulo: pallet == null || !pallet.estaAbierto
              ? 'Escanear pallet (PLT-...)'
              : 'Escanear bulto (BUL-...) o cambiar pallet',
          hint: pallet == null || !pallet.estaAbierto
              ? 'PLT-DDMMAA-0000'
              : 'Escanee BUL-... para asociar o PLT-... para cargar',
          enabled: isOnline,
          isSending: provider.isBusy,
          onSubmitCode: _procesarEscaneo,
          onRestoreScannerFocus: () =>
              _scannerKey.currentState?.forceScannerFocus(),
        ),
        const SizedBox(height: 12),
        TarjetaInfo(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BotonGrande(
                texto: 'Crear nuevo pallet',
                icono: Icons.add_box_outlined,
                variante: BotonVariante.secundario,
                loading: provider.isBusy,
                onPressed: isOnline ? _crearNuevoPallet : null,
              ),
              if (pallet != null) ...[
                const SizedBox(height: 10),
                BotonGrande(
                  texto: 'Reimprimir etiqueta PLT',
                  icono: Icons.print_outlined,
                  variante: BotonVariante.secundario,
                  onPressed: isOnline
                      ? () => context.push(
                            '/etiquetas/reimprimir?codigo=${Uri.encodeComponent(pallet.codigo)}',
                          )
                      : null,
                ),
                if (pallet.estaAbierto) ...[
                  const SizedBox(height: 10),
                  BotonGrande(
                    texto: 'Cerrar pallet',
                    icono: Icons.lock_outline,
                    variante: BotonVariante.exito,
                    loading: provider.isBusy,
                    onPressed: isOnline && pallet.bultos.isNotEmpty
                        ? () async {
                            final ok = await DialogoConfirmar.mostrar(
                              context,
                              titulo: 'Cerrar pallet ${pallet.codigo}',
                              mensaje:
                                  'Al cerrarlo no podrá agregar ni retirar bultos a menos que lo reabra antes de ubicarlo.',
                              confirmarTexto: 'Cerrar pallet',
                            );
                            if (ok) {
                              await provider.cerrarPallet();
                            }
                          }
                        : null,
                  ),
                  if (pallet.bultos.isEmpty) ...[
                    const SizedBox(height: 10),
                    BotonGrande(
                      texto: 'Eliminar pallet vacío',
                      icono: Icons.delete_outline,
                      variante: BotonVariante.peligro,
                      loading: provider.isBusy,
                      onPressed: isOnline
                          ? () async {
                              final ok = await DialogoConfirmar.mostrar(
                                context,
                                titulo: 'Eliminar pallet vacío',
                                mensaje:
                                    '¿Eliminar el pallet ${pallet.codigo}? El código no se reutilizará.',
                                confirmarTexto: 'Eliminar',
                                destructivo: true,
                              );
                              if (ok) {
                                await provider.eliminarPallet();
                              }
                            }
                          : null,
                    ),
                  ],
                ],
                if (pallet.estaCerrado) ...[
                  const SizedBox(height: 10),
                  BotonGrande(
                    texto: 'Reabrir pallet',
                    icono: Icons.lock_open_outlined,
                    variante: BotonVariante.secundario,
                    loading: provider.isBusy,
                    onPressed: isOnline
                        ? () async {
                            await provider.reabrirPallet();
                          }
                        : null,
                  ),
                  const SizedBox(height: 10),
                  BotonGrande(
                    texto: 'Ir a ubicar pallet',
                    icono: Icons.forklift,
                    onPressed: isOnline
                        ? () => context.push(
                              '/ubicar?codigo=${Uri.encodeComponent(pallet.codigo)}',
                            )
                        : null,
                  ),
                ],
                if (pallet.estaUbicado || pallet.estaDespachado) ...[
                  const SizedBox(height: 10),
                  FranjaResultado(
                    resultado: ResultadoMensaje.info(
                      'El pallet está ${pallet.estado}; ya no admite asociación ni reapertura.',
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}
