import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/barra_progreso.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../providers/aforo_provider.dart';

/// Listado de aforos activados en estado `EN_PROCESO` (`GET /api/v1/aforos`).
class AforosPendientesPage extends StatefulWidget {
  const AforosPendientesPage({super.key});

  @override
  State<AforosPendientesPage> createState() => _AforosPendientesPageState();
}

class _AforosPendientesPageState extends State<AforosPendientesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AforoProvider>().cargarAforos();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AforoProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;

    return KosmosScaffold(
      titulo: 'Aforos en proceso',
      extraActions: [
        IconButton(
          tooltip: 'Actualizar aforos',
          onPressed: isOnline && !provider.loadingList
              ? provider.cargarAforos
              : null,
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: FranjaResultado(
              resultado: ResultadoMensaje.info(
                'El operario registra conteos y genera seriales. Activar, cerrar o cancelar un aforo corresponde al Supervisor desde la web.',
              ),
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
                ? const IndicadorCarga(mensaje: 'Consultando aforos...')
                : provider.aforos.isEmpty
                    ? EstadoVacio(
                        titulo: 'No hay aforos en proceso',
                        subtitulo:
                            'Cuando el Supervisor active un aforo en la web aparecerá aquí.',
                        icono: Icons.fact_check_outlined,
                        accionTexto: 'Actualizar',
                        onAccion: isOnline ? provider.cargarAforos : null,
                      )
                    : RefreshIndicator(
                        onRefresh: provider.cargarAforos,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                          itemCount: provider.aforos.length +
                              (provider.hasMore ? 1 : 0),
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            if (index == provider.aforos.length) {
                              return BotonGrande(
                                texto: 'Cargar más aforos',
                                variante: BotonVariante.secundario,
                                loading: provider.loadingMore,
                                onPressed: isOnline
                                    ? provider.cargarMasAforos
                                    : null,
                              );
                            }

                            final aforo = provider.aforos[index];
                            return TarjetaInfo(
                              onTap: () async {
                                await context.push('/aforos/${aforo.id}');
                                if (context.mounted) {
                                  provider.cargarAforos();
                                }
                              },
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
                                  const SizedBox(height: 6),
                                  if (aforo.bl != null)
                                    Text(
                                      'BL ${aforo.bl!.numeroBl}${aforo.bl!.cliente != null ? ' · ${aforo.bl!.cliente}' : ''}',
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  const SizedBox(height: 10),
                                  BarraProgreso(
                                    etiqueta: 'Líneas contadas',
                                    actual: aforo.lineasContadas,
                                    total: aforo.lineasTotal,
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
    );
  }
}
