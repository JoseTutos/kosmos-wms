import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/dialogo_confirmar.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/recepcion_models.dart';
import '../providers/recepcion_provider.dart';

/// Confirmación final de recepción (`POST /api/v1/recepciones/{bl}/finalizar`).
class FinalizarRecepcionPage extends StatefulWidget {
  const FinalizarRecepcionPage({super.key, required this.blId});

  final int blId;

  @override
  State<FinalizarRecepcionPage> createState() => _FinalizarRecepcionPageState();
}

class _FinalizarRecepcionPageState extends State<FinalizarRecepcionPage> {
  final _obsCtrl = TextEditingController();
  String? _idempotencyKey;
  bool _finalizada = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RecepcionProvider>().cargarRecepcion(widget.blId);
    });
  }

  @override
  void dispose() {
    _obsCtrl.dispose();
    super.dispose();
  }

  Future<void> _finalizar(BlRecepcion rec) async {
    final obs = _obsCtrl.text.trim();
    if (rec.requiereObservacion && obs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hay diferencias con el manifiesto: ingrese una observación obligatoria.',
          ),
          backgroundColor: KosmosColors.error,
        ),
      );
      return;
    }

    final confirmed = await DialogoConfirmar.mostrar(
      context,
      titulo: 'Finalizar recepción ${rec.numeroBl}',
      mensaje:
          'Esta acción no se puede deshacer: la recepción no se reabre y toda la mercancía quedará en CUARENTENA.',
      confirmarTexto: 'Confirmar y finalizar',
    );
    if (!confirmed || !mounted) return;

    _idempotencyKey ??= const Uuid().v4();
    final ok = await context.read<RecepcionProvider>().finalizarRecepcion(
          blId: rec.blId,
          observacion: obs,
          idempotencyKey: _idempotencyKey,
        );

    if (ok && mounted) {
      _idempotencyKey = null;
      setState(() => _finalizada = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecepcionProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final rec = provider.recepcion;

    return KosmosScaffold(
      titulo: 'Finalizar recepción',
      subtitulo: rec != null ? 'BL ${rec.numeroBl}' : null,
      isSending: provider.isBusy,
      body: provider.loadingDetalle && rec == null
          ? const IndicadorCarga(mensaje: 'Calculando resumen de recepción...')
          : rec == null
              ? EstadoVacio(
                  titulo: 'No se pudo cargar la recepción',
                  accionTexto: 'Reintentar',
                  onAccion: () => provider.cargarRecepcion(widget.blId),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (provider.banner != null) ...[
                            FranjaResultado(
                              resultado: provider.banner,
                              onCerrar: provider.clearBanner,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_finalizada || rec.estaRecibido) ...[
                            TarjetaInfo(
                              borderColor: KosmosColors.success,
                              backgroundColor: KosmosColors.successBg,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.check_circle,
                                        color: KosmosColors.success,
                                        size: 28,
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Recepción finalizada',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: KosmosColors.success,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'El BL ${rec.numeroBl} pasó a estado ${rec.estado}. La mercancía quedó registrada en CUARENTENA.',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      color: KosmosColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  BotonGrande(
                                    texto: 'Volver a la lista de BLs',
                                    onPressed: () => context.go('/recepcion'),
                                  ),
                                  const SizedBox(height: 10),
                                  BotonGrande(
                                    texto: 'Ir al inicio',
                                    variante: BotonVariante.secundario,
                                    onPressed: () => context.go('/inicio'),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            TarjetaInfo(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Comparación esperado vs. recibido',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: KosmosColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      BadgeEstado.porEstado(rec.estado),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  _ComparacionFila(
                                    etiqueta: 'Bultos',
                                    esperado: '${rec.bultos.esperados}',
                                    recibido: '${rec.bultos.recibidos}',
                                    diferencia: '${rec.bultos.diferencia}',
                                    tieneDiferencia: rec.bultos.diferencia != 0,
                                  ),
                                  const Divider(height: 20),
                                  _ComparacionFila(
                                    etiqueta: 'Unidades',
                                    esperado: KosmosFormatters.cantidad(
                                      rec.unidades.esperadas,
                                    ),
                                    recibido: KosmosFormatters.cantidad(
                                      rec.unidades.recibidas,
                                    ),
                                    diferencia: KosmosFormatters.cantidad(
                                      KosmosFormatters.parseDouble(
                                            rec.unidades.recibidas,
                                          ) -
                                          KosmosFormatters.parseDouble(
                                            rec.unidades.esperadas,
                                          ),
                                    ),
                                    tieneDiferencia:
                                        KosmosFormatters.parseDouble(
                                              rec.unidades.recibidas,
                                            ) !=
                                            KosmosFormatters.parseDouble(
                                              rec.unidades.esperadas,
                                            ),
                                  ),
                                  const Divider(height: 20),
                                  _ComparacionFila(
                                    etiqueta:
                                        'Peso bruto (tol. ±${rec.pesoKg.toleranciaPct}%)',
                                    esperado:
                                        '${KosmosFormatters.cantidad(rec.pesoKg.esperado)} kg',
                                    recibido:
                                        '${KosmosFormatters.cantidad(rec.pesoKg.recibido)} kg',
                                    diferencia:
                                        '${KosmosFormatters.cantidad(rec.pesoKg.diferencia)} kg',
                                    tieneDiferencia:
                                        !rec.pesoKg.dentroDeTolerancia,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (rec.bultos.sinPallet > 0) ...[
                              FranjaResultado(
                                resultado: ResultadoMensaje.error(
                                  'Hay ${rec.bultos.sinPallet} bulto(s) sin pallet asignado. Ármelos en un pallet antes de finalizar.',
                                  codigo: 'BULTOS_SIN_PALLET',
                                  detalle: provider
                                          .bultosSinPalletDetectados.isNotEmpty
                                      ? 'Bultos pendientes: ${provider.bultosSinPalletDetectados.join(', ')}'
                                      : null,
                                ),
                                accionTexto: 'Ir a armar pallet',
                                onAccion: () async {
                                  await context.push(
                                    '/recepcion/${rec.blId}/pallet',
                                  );
                                  if (context.mounted) {
                                    provider.cargarRecepcion(rec.blId);
                                  }
                                },
                              ),
                              const SizedBox(height: 12),
                            ],
                            FranjaResultado(
                              resultado: ResultadoMensaje.advertencia(
                                'La recepción no se reabre tras finalizar y toda la mercancía quedará en estado CUARENTENA.',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TarjetaInfo(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    rec.requiereObservacion
                                        ? 'Observación obligatoria (diferencias detectadas)'
                                        : 'Observación de recepción (opcional)',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: rec.requiereObservacion
                                          ? KosmosColors.error
                                          : KosmosColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: _obsCtrl,
                                    enabled: !provider.isBusy && isOnline,
                                    maxLines: 3,
                                    maxLength: 1000,
                                    decoration: InputDecoration(
                                      hintText:
                                          'Describa novedades, faltantes, sobrantes o diferencia de peso...',
                                      errorText: provider
                                          .fieldErrors['observacion']
                                          ?.firstOrNull,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  BotonGrande(
                                    texto: 'Finalizar recepción',
                                    icono: Icons.check_circle_outline,
                                    variante: BotonVariante.exito,
                                    loading: provider.isBusy,
                                    onPressed: isOnline && rec.puedeFinalizar
                                        ? () => _finalizar(rec)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _ComparacionFila extends StatelessWidget {
  const _ComparacionFila({
    required this.etiqueta,
    required this.esperado,
    required this.recibido,
    required this.diferencia,
    required this.tieneDiferencia,
  });

  final String etiqueta;
  final String esperado;
  final String recibido;
  final String diferencia;
  final bool tieneDiferencia;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Text(
            etiqueta,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: KosmosColors.textPrimary,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'Esperado',
                style: TextStyle(fontSize: 12.5, color: KosmosColors.textSecondary),
              ),
              Text(esperado, style: KosmosTypography.mono(fontSize: 15)),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'Recibido',
                style: TextStyle(fontSize: 12.5, color: KosmosColors.textSecondary),
              ),
              Text(recibido, style: KosmosTypography.mono(fontSize: 15)),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'Dif.',
                style: TextStyle(fontSize: 12.5, color: KosmosColors.textSecondary),
              ),
              Text(
                diferencia,
                style: KosmosTypography.mono(
                  fontSize: 15,
                  color: tieneDiferencia
                      ? KosmosColors.warning
                      : KosmosColors.success,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
