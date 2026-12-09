import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/scanner/camera_scanner_sheet.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/recepcion_models.dart';
import '../providers/recepcion_provider.dart';

/// Listado de BLs disponibles para recepción (`PROGRAMADO` y `EN_RECEPCION`).
class SeleccionarBlPage extends StatefulWidget {
  const SeleccionarBlPage({super.key});

  @override
  State<SeleccionarBlPage> createState() => _SeleccionarBlPageState();
}

class _SeleccionarBlPageState extends State<SeleccionarBlPage> {
  final _searchCtrl = TextEditingController();
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RecepcionProvider>().cargarBls(query: '');
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _buscar(String query) async {
    await context.read<RecepcionProvider>().cargarBls(query: query);
  }

  Future<void> _escanearBl(String code) async {
    final cleaned = code.trim().toUpperCase();
    _searchCtrl.text = cleaned;
    await _buscar(cleaned);
    if (!mounted) return;
    final items = context.read<RecepcionProvider>().bls;
    final exact = items.where(
      (b) => b.numeroBl.toUpperCase() == cleaned,
    );
    if (exact.length == 1) {
      _abrirBl(exact.first);
    }
  }

  Future<void> _abrirBl(BlResumen bl) async {
    await context.push('/recepcion/${bl.id}');
    if (mounted) {
      context.read<RecepcionProvider>().cargarBls();
      _scannerKey.currentState?.forceScannerFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecepcionProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline,
      isBusy: provider.loadingList,
      onScan: _escanearBl,
      child: KosmosScaffold(
        titulo: 'Recepción · Seleccionar BL',
        extraActions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: isOnline && !provider.loadingList
                ? () => _buscar(_searchCtrl.text)
                : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      enabled: isOnline,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.search,
                      style: KosmosTypography.mono(fontSize: 16),
                      decoration: InputDecoration(
                        labelText: 'Buscar o escanear número de BL',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _buscar('');
                                },
                                icon: const Icon(Icons.clear),
                              )
                            : null,
                      ),
                      onSubmitted: _buscar,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      onPressed: isOnline
                          ? () async {
                              final code = await CameraScannerSheet.scan(
                                context,
                                title: 'Escanear número de BL',
                              );
                              if (code != null && code.isNotEmpty) {
                                _escanearBl(code);
                              }
                            }
                          : null,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(56, 54),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Icon(Icons.photo_camera_outlined),
                    ),
                  ),
                ],
              ),
            ),
            if (provider.listError != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: FranjaResultado(
                  resultado: ResultadoMensaje.error(provider.listError!),
                ),
              ),
            Expanded(
              child: provider.loadingList
                  ? const IndicadorCarga(mensaje: 'Consultando BLs...')
                  : provider.bls.isEmpty
                      ? EstadoVacio(
                          titulo: 'No hay BLs pendientes de recepción',
                          subtitulo: _searchCtrl.text.isNotEmpty
                              ? 'Pruebe limpiando el filtro de búsqueda.'
                              : 'Los BLs en estado PROGRAMADO o EN_RECEPCION aparecerán aquí.',
                          icono: Icons.inventory_2_outlined,
                          accionTexto: 'Actualizar',
                          onAccion: isOnline
                              ? () => _buscar(_searchCtrl.text)
                              : null,
                        )
                      : RefreshIndicator(
                          onRefresh: () => _buscar(_searchCtrl.text),
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: provider.bls.length +
                                (provider.hasMore ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              if (index == provider.bls.length) {
                                return BotonGrande(
                                  texto: 'Cargar más BLs',
                                  variante: BotonVariante.secundario,
                                  loading: provider.loadingMore,
                                  onPressed: isOnline
                                      ? provider.cargarMasBls
                                      : null,
                                );
                              }

                              final bl = provider.bls[index];
                              return TarjetaInfo(
                                onTap: () => _abrirBl(bl),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            bl.numeroBl,
                                            style: KosmosTypography.mono(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        BadgeEstado.porEstado(bl.estado),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    if (bl.cliente != null)
                                      Text(
                                        '${bl.cliente!.codigo} · ${bl.cliente!.razonSocial}',
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          color: KosmosColors.textPrimary,
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Text(
                                          'Bultos esperados: ${bl.bultosEsperados}',
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            color: KosmosColors.textSecondary,
                                          ),
                                        ),
                                        const Spacer(),
                                        if (bl.fechaIngreso != null)
                                          Text(
                                            KosmosFormatters.fechaHora(
                                              bl.fechaIngreso,
                                              incluirHora: false,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              color: KosmosColors.textSecondary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
